# 4. Incremental models

## The one-sentence answer

An incremental model only processes rows that are new (or changed) since the last run, instead of rebuilding the whole table.

## The shape

```sql
{{
    config(
        materialized='incremental',
        unique_key='order_id'
    )
}}

select * from {{ ref('stg_orders') }}

{% if is_incremental() %}
    where ordered_at > (select coalesce(max(ordered_at), '1900-01-01') from {{ this }})
{% endif %}
```

Two things to notice:

1. The `{% if is_incremental() %}` block is **only included after the first run**. First run = full build. Every run after that = filter to new rows.
2. `unique_key` tells dbt how to identify a row when it needs to update vs insert.

## What dbt actually does

First run (table doesn't exist yet):
```sql
create table fct_orders as
    select * from stg_orders
```

Second run (table exists, `is_incremental()` returns true):
```sql
merge into fct_orders target
using (
    select * from stg_orders
    where ordered_at > (select coalesce(max(ordered_at), '1900-01-01') from fct_orders)
) source
on target.order_id = source.order_id
when matched then update set ...
when not matched then insert ...
```

The exact SQL differs per adapter — Postgres uses `delete + insert`, Snowflake uses `merge`, BigQuery uses `merge`. dbt picks the right one.

## `unique_key` matters

Without it, dbt will just `insert` new rows. If a row with `order_id = 1001` already exists, you get duplicates.

With it, dbt updates the existing row and inserts the rest. Safer in 99% of cases.

For composite keys:

```sql
{{ config(materialized='incremental', unique_key=['order_id', 'line_number']) }}
```

## Forcing a full rebuild

```bash
dbt run --select fct_orders --full-refresh
```

The `is_incremental()` block is skipped, the table is dropped and rebuilt. Do this when:

- Schema changed (new column added).
- The incremental logic is wrong and you've corrupted data.
- A long backfill needs to catch up.

`on_schema_change` config can automate some of this:

```sql
{{
    config(
        materialized='incremental',
        unique_key='order_id',
        on_schema_change='append_new_columns'
    )
}}
```

Options: `ignore`, `fail`, `append_new_columns`, `sync_all_columns`. `append_new_columns` is the common pick.

## Incremental strategies

The default strategy varies by adapter. Override:

```sql
{{
    config(
        materialized='incremental',
        unique_key='order_id',
        incremental_strategy='merge'
    )
}}
```

- **`merge`** — upsert. Most common.
- **`append`** — insert only, no dedup. Faster, but you need to guarantee no duplicates upstream.
- **`delete+insert`** — Postgres default. Deletes matching rows then inserts.
- **`insert_overwrite`** — BigQuery / Spark. Replace whole partitions.

## Late-arriving data

`where ordered_at > max(ordered_at)` is naïve. If `ordered_at` is set at order creation but the row is mutable, an update at `2024-01-01 10:00:00` arriving today won't be picked up.

Better: use a separate `updated_at` column.

```sql
{% if is_incremental() %}
    where updated_at > (select coalesce(max(updated_at), '1900-01-01') from {{ this }})
{% endif %}
```

If you don't have one, ask whoever ingests the data to add it. Don't paper over with `where ordered_at > max(ordered_at) - interval '7 days'` — it works until the day it doesn't.

## When NOT to use incremental

- The table is small (< a few million rows). `table` materialization is simpler.
- You can't reliably identify what changed. Don't fake it.
- The transformation depends on a window over the *whole* history (e.g. running totals). You'd compute it wrong.

## Common pitfalls

- Forgetting `unique_key`, getting duplicates, blaming dbt. dbt did what you told it.
- Using `ordered_at` as the filter and forgetting that updates can backdate. Use `updated_at`.
- Letting `dbt run --full-refresh` become a daily habit. If you `--full-refresh` every day, you don't need incremental.
- Building an incremental model that depends on a `view`. The view recomputes, then the incremental filters — defeating the point. Make the upstream a table or also incremental.

## What's next

Tracking changes over time with snapshots.

→ [05-snapshots.md](05-snapshots.md)
