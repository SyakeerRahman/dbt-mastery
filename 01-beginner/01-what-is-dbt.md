# 1. What dbt is

## The one-sentence answer

dbt is a tool that turns a folder of `SELECT` statements into a tested, documented, version-controlled set of tables and views in your warehouse.

## The mental model

```
   raw tables                  dbt project                      analytics tables
   ───────────                 ─────────────                     ─────────────────
   raw.customers   ─────►   models/staging/stg_customers.sql ──► analytics.stg_customers
   raw.orders      ─────►   models/staging/stg_orders.sql    ──► analytics.stg_orders
                            models/marts/fct_orders.sql      ──► analytics.fct_orders
                                          │
                                          └── ref('stg_orders')
                                              ref('stg_customers')
```

dbt does **T**, the transform step of ELT. Loading raw data is somebody else's job (Fivetran, Airbyte, custom Python). dbt picks up from there.

## What "transform" means here

A `.sql` file in `models/`:

```sql
select
    customer_id,
    lower(email) as email,
    country_code
from {{ source('raw', 'customers') }}
```

`dbt run` turns that into either a view or a table in your warehouse. You don't write `CREATE VIEW … AS`. dbt does that. You just write the `SELECT`.

## Why it's worth learning

- **Refs replace hand-coded dependencies.** `{{ ref('stg_orders') }}` lets dbt build a DAG and run your models in the right order.
- **Tests are first-class.** You declare `not_null` and `unique` on columns in a YAML file; dbt runs them as SQL.
- **Docs are free.** dbt generates a navigable site from your model descriptions and the warehouse catalog.
- **Everything is in git.** No more "what does this view do?" — open the file.

## What dbt is not

- Not an ingestion tool. It does not move data from sources into your warehouse.
- Not an orchestrator. It runs as a CLI; Airflow / Dagster / dbt Cloud schedule it.
- Not a BI tool. It produces tables; Looker / Metabase / Power BI query them.

## Common pitfalls

- Trying to use dbt for row-by-row Python logic. If it's not a `SELECT`, dbt is the wrong shape.
- Building dbt models on top of *application database* tables directly. Ingest a snapshot into the warehouse first, then transform.
- Skipping `ref()` and hardcoding schema names. You lose the DAG and the environment-switching.

## What's next

How a dbt project is laid out on disk.

→ [02-project-anatomy.md](02-project-anatomy.md)
