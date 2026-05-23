# 1. Materializations deep dive

## The one-sentence answer

A materialization is the strategy dbt uses to put your `SELECT` into the warehouse: `view` rebuilds every query, `table` rebuilds every run, `incremental` only processes new rows, `ephemeral` doesn't materialize at all.

## The four, side by side

| | view | table | incremental | ephemeral |
|---|---|---|---|---|
| What dbt does | `CREATE VIEW … AS` | `CREATE TABLE … AS` (full rebuild) | `MERGE`/`INSERT` of new rows | inlines as a CTE |
| Storage | none | full | full | none |
| Query speed | slow (recomputes) | fast | fast | depends |
| Build time | instant | proportional to rows | proportional to new rows | n/a |
| When to use | staging, light cleanup | small/medium marts | large append-only data | reusable CTEs |

## Default by folder

In `dbt_project.yml`:

```yaml
models:
  mastery:
    staging:
      +materialized: view
    intermediate:
      +materialized: ephemeral
    marts:
      +materialized: table
```

Override per model:

```sql
{{ config(materialized='incremental', unique_key='order_id') }}
```

Per-model config wins.

## When to use which

**view** — staging models, light renames, low-volume aggregates queried rarely. The query plan does the work; you don't pay storage. Downside: every query against it re-executes the underlying SQL.

**table** — small to medium marts that get queried often. Rebuild on every `dbt run`. Simple. If `dbt run` takes too long, this is the first thing to convert to incremental.

**incremental** — fact tables that grow over time and have a reliable "what changed" signal (a timestamp, a sequential ID). See [03-incremental-models.md](03-incremental-models.md).

**ephemeral** — small CTEs you want to reuse across models without writing them to the warehouse. Useful for an intermediate calculation pulled into three downstream models. Avoid for anything heavy — the CTE is inlined into every consumer, multiplying work.

## Ephemeral in action

`models/intermediate/int_recent_orders.sql`:

```sql
{{ config(materialized='ephemeral') }}

select * from {{ ref('stg_orders') }}
where ordered_at > current_date - interval '30 days'
```

Used by:

```sql
select customer_id, count(*) from {{ ref('int_recent_orders') }} group by 1
```

Compiles to:

```sql
with int_recent_orders as (
    select * from analytics_dev_staging.stg_orders
    where ordered_at > current_date - interval '30 days'
)
select customer_id, count(*) from int_recent_orders group by 1
```

Inspect with `dbt compile` — ephemeral is one of those things that surprises people the first time.

## Other materializations exist

- **`materialized_view`** (Snowflake, BigQuery, Postgres 14+) — warehouse-native materialized views. Read your adapter docs.
- **Custom materializations** — you can write your own. Almost no one does. Don't, unless the four above truly don't fit.

## Common pitfalls

- `view` on a 100M-row staging model that downstream marts hit constantly. The view recomputes every query. Switch to `table`.
- `table` for a 10B-row fact rebuilt nightly when only 1M rows change. Switch to `incremental`.
- `ephemeral` for a CTE that gets used in 8 downstream models. Each consumer pays the full cost. Use `table` and `ref` it.
- Setting `+materialized` on the project root and being surprised when staging models are tables. Set it per folder.

## What's next

The templating language that lets us configure materializations and write logic inside SQL.

→ [02-jinja-basics.md](02-jinja-basics.md)
