# 5. Snapshots

## The one-sentence answer

A snapshot is a slowly-changing-dimension (SCD2) record of how a source table has looked over time — dbt builds it by appending new rows with `valid_from` / `valid_to` columns each time something changes.

## The mental model

`raw.customers` is mutable — when a customer changes their email, the row updates in place. History is lost.

A snapshot is the fix:

```
At T0: customer 1 has email = aisha@old.com
At T1: customer 1 updates email to aisha@new.com
```

The snapshot table holds:

| customer_id | email          | dbt_valid_from | dbt_valid_to     |
|---|---|---|---|
| 1 | aisha@old.com  | T0             | T1               |
| 1 | aisha@new.com  | T1             | (null = current) |

You can now query "what was customer 1's email on date X?"

## The shape

`snapshots/customers_snapshot.sql`:

```jinja
{% snapshot customers_snapshot %}

{{
    config(
        target_schema='snapshots',
        unique_key='customer_id',
        strategy='timestamp',
        updated_at='updated_at',
        invalidate_hard_deletes=True
    )
}}

select * from {{ source('raw', 'customers') }}

{% endsnapshot %}
```

Run with:

```bash
dbt snapshot
```

dbt creates four bookkeeping columns: `dbt_scd_id`, `dbt_updated_at`, `dbt_valid_from`, `dbt_valid_to`. Each `dbt snapshot` invocation diffs the source against the snapshot and appends a new row whenever something changed.

## Two strategies

**`strategy: timestamp`** — uses an `updated_at` column. Fast, correct when the column is trustworthy.

```jinja
strategy='timestamp',
updated_at='updated_at'
```

**`strategy: check`** — compares specified columns row-by-row. Slower, but works when there's no reliable `updated_at`.

```jinja
strategy='check',
check_cols=['email', 'country_code']
-- or:
check_cols='all'
```

Pick `timestamp` if you can.

## Hard deletes

Sources sometimes delete rows. By default dbt's snapshot doesn't notice — the missing row just stops getting new versions.

```jinja
invalidate_hard_deletes=True
```

Now when a `customer_id` disappears from the source, dbt closes the open snapshot row by setting `dbt_valid_to = current_timestamp`.

## Querying a snapshot

"All current customers" (what `raw.customers` would have shown today):

```sql
select * from {{ ref('customers_snapshot') }}
where dbt_valid_to is null
```

"What did customer 1 look like on 2024-03-01":

```sql
select * from {{ ref('customers_snapshot') }}
where customer_id = 1
  and '2024-03-01' >= dbt_valid_from
  and ('2024-03-01' < dbt_valid_to or dbt_valid_to is null)
```

Snapshots usually feed an `int_customer_history.sql` or a `dim_customers_history` mart that exposes these queries cleanly.

## Where to put them

The convention is `snapshots/`. Configure once in `dbt_project.yml`:

```yaml
snapshots:
  mastery:
    +target_schema: snapshots
```

Snapshots live in their own schema because they're durable history — you don't want them rebuilt with every `dbt run --full-refresh`.

## When to snapshot

- Source table mutates in place AND you care about history.
- Source table is a "current state" view of something (customer profile, subscription tier, product price).
- An audit log doesn't already exist.

Don't snapshot append-only sources (event logs, orders). They already have history.

## Common pitfalls

- Snapshotting a model (`ref(...)`) instead of a source. You can, but it's almost always wrong — model output is rebuildable, source data is not.
- Using `strategy: check` when `updated_at` exists. You're doing a full table scan diff for no reason.
- Forgetting that snapshots are *durable*. `dbt clean` does NOT drop them. If you mess one up, you have to drop the schema manually.
- Setting `target_schema` to your dev schema. Now your local snapshots and prod snapshots collide. Always target a dedicated `snapshots` schema, and use the `generate_schema_name` macro to keep them separate per env.

## What's next

The labs. Take an existing model incremental, write a macro, run a snapshot.

→ [hands-on/lab-01-go-incremental.md](hands-on/lab-01-go-incremental.md)
