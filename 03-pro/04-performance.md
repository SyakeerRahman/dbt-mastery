# 4. Performance tuning

## The one-sentence answer

Slow dbt projects are almost always slow because of materialization choices, not SQL — fix the materialization first, then look at warehouse-specific features.

## The decision tree

```
Is this model > 10M rows or > 5 minutes to build?
├── No → table. Stop.
└── Yes → does it have a reliable updated_at?
         ├── No → table + partition pruning. See "Partitioning" below.
         └── Yes → incremental. Done.
```

That's 80% of dbt performance tuning right there.

## Materialization at scale

| Size | Read pattern | Materialization |
|---|---|---|
| < 1M rows | any | `table` |
| 1M – 100M | re-query often | `table` |
| 1M – 100M | once a day, has timestamp | `incremental` |
| > 100M | re-query rarely | `incremental` |
| > 100M | re-query often, has natural partition | `incremental` + partitioning |

## Postgres-specific: indexes and partitioning

Postgres won't auto-index dbt's output tables. You add them:

```sql
{{
    config(
        materialized='table',
        indexes=[
            {'columns': ['customer_id']},
            {'columns': ['ordered_at'], 'type': 'btree'},
            {'columns': ['order_id'], 'unique': True}
        ]
    )
}}
```

dbt creates the indexes after the `CREATE TABLE AS`. For partitioning (large tables on Postgres 11+), use `post_hook`:

```sql
{{
    config(
        materialized='table',
        post_hook=[
            "create index if not exists idx_{{ this.name }}_customer on {{ this }} (customer_id)"
        ]
    )
}}
```

## Snowflake-specific: clustering

```sql
{{
    config(
        materialized='table',
        cluster_by=['ordered_at', 'customer_id']
    )
}}
```

Clustering keys help Snowflake's micro-partition pruning. Use them on tables > 1TB or where queries always filter on the same column.

## BigQuery-specific: partitioning + clustering

```sql
{{
    config(
        materialized='incremental',
        partition_by={
            "field": "ordered_at",
            "data_type": "date",
            "granularity": "day"
        },
        cluster_by=['customer_id'],
        incremental_strategy='insert_overwrite'
    )
}}
```

`insert_overwrite` replaces the whole partition for `ordered_at = today`, instead of merging row-by-row. Vastly faster on large fact tables.

## ephemeral, again

Ephemeral models are CTEs inlined into every downstream consumer. If 8 marts consume the same `int_recent_orders` ephemeral, that CTE runs 8 times. Promote to `view` or `table` once you cross 2-3 consumers.

## Late-binding views

On Redshift and some others, a view fails when you drop the table it depends on. Late-binding views skip that check:

```sql
{{ config(materialized='view', bind=False) }}
```

Use it when downstream views point at incrementals that get full-refreshed.

## Reading run_results

After `dbt run`, `target/run_results.json` lists every node with timing:

```bash
jq '.results[] | {name: .unique_id, status: .status, time: .execution_time}' \
   target/run_results.json | sort -k4 -n
```

Sort by execution time. Tune the top 5%. That's where the wins are.

## Threads

In `profiles.yml`:

```yaml
threads: 8           # default 1. Most warehouses are happy with 4-16.
```

dbt builds independent nodes in parallel. Threads = how many warehouse connections it opens. Snowflake/BigQuery: crank up. Postgres: easy on this — connections are heavy.

## Skipping the slow stuff during dev

```bash
dbt run --exclude tag:slow
dbt run --select tag:fast
```

Tag models in `dbt_project.yml`:

```yaml
models:
  mastery:
    marts:
      finance:
        +tags: ['slow']
```

Dev iterations: skip slow stuff. CI: run the lot.

## Materialized views

Modern warehouses support these natively. dbt 1.6+ has a `materialized_view` materialization:

```sql
{{
    config(
        materialized='materialized_view',
        on_configuration_change='apply'
    )
}}
```

Warehouse refreshes the MV automatically. You don't `dbt run` it as often. Adoption is uneven — check your adapter docs.

## Common pitfalls

- Optimizing the SQL of a `view` that takes 30s to recompute on every query. Make it a `table`. Stop optimizing.
- Adding indexes to every table "to be safe." Indexes slow down writes. Index columns you actually filter on.
- Using `--threads 64` without checking warehouse concurrency limits. Snowflake will queue you; Postgres will keel over.
- Pinning to `--full-refresh` because "incremental is flaky." Either the upstream is unreliable (fix that), or your `is_incremental()` filter is wrong (fix that). `--full-refresh` is not a fix.

## What's next

Exposing what you've built to the rest of the org.

→ [05-exposures-and-metrics.md](05-exposures-and-metrics.md)
