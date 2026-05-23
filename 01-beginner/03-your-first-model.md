# 3. Your first model

## The one-sentence answer

A model is a `.sql` file containing one `SELECT`; `dbt run` turns it into a view or table in your warehouse.

## The shape

```sql
-- models/staging/stg_customers.sql

with source as (
    select * from {{ source('raw', 'customers') }}
),

renamed as (
    select
        customer_id,
        lower(email) as email,
        country_code,
        signed_up_at
    from source
)

select * from renamed
```

A few rules:

- One `SELECT` per file. dbt wraps it in `CREATE VIEW AS …` (or `CREATE TABLE AS …`) for you.
- No semicolons at the end. dbt is composing this into a bigger statement.
- No `CREATE`, `DROP`, `INSERT`. Just `SELECT`.
- The file name (without `.sql`) is the model name. `stg_customers.sql` becomes a model called `stg_customers`.

## ref() — the magic glue

Once `stg_customers` exists, another model can use it:

```sql
-- models/marts/dim_customers.sql

select
    customer_id,
    email,
    country_code
from {{ ref('stg_customers') }}
```

`{{ ref('stg_customers') }}` compiles to the fully-qualified name (`analytics_dev_staging.stg_customers`) and tells dbt that `dim_customers` depends on `stg_customers`. That's how dbt builds the DAG.

## Running

```bash
dbt run
```

Output looks like:

```
1 of 2 START sql view model analytics_dev_staging.stg_customers ......... [RUN]
1 of 2 OK   created sql view model analytics_dev_staging.stg_customers ... [CREATE VIEW in 0.10s]
2 of 2 START sql table model analytics_dev_marts.dim_customers .......... [RUN]
2 of 2 OK   created sql table model analytics_dev_marts.dim_customers .... [SELECT 8 in 0.04s]
```

Run a subset:

```bash
dbt run --select stg_customers          # just one
dbt run --select stg_customers+         # this and everything downstream
dbt run --select +dim_customers         # this and everything upstream
```

## The four materializations

Set in the model itself or in `dbt_project.yml`:

```sql
{{ config(materialized='view') }}        -- default. Always fresh. No storage.
{{ config(materialized='table') }}       -- rebuilt each run. Fast to query.
{{ config(materialized='incremental') }} -- only new rows. We'll do this in amateur.
{{ config(materialized='ephemeral') }}   -- inlined as a CTE downstream. No DB object.
```

Default for `staging/` should be `view`. Default for `marts/` should be `table`. We'll revisit this in [02-amateur/01-materializations.md](../02-amateur/01-materializations.md).

## Compile before you run

```bash
dbt compile --select stg_customers
```

Writes the rendered SQL (no Jinja) to `target/compiled/.../stg_customers.sql`. Open it. This is exactly what dbt will send to Postgres.

## Common pitfalls

- Writing `from raw.customers` instead of `from {{ source('raw', 'customers') }}`. Both work, but the second one gives you dependency tracking and source tests.
- Adding a semicolon at the end. Most warehouses are lenient; some aren't. Just don't.
- Naming a model the same as a source table. Use the `stg_` prefix to disambiguate.

## What's next

Where raw data comes from (sources) and how to bring tiny lookup tables in (seeds).

→ [04-sources-and-seeds.md](04-sources-and-seeds.md)
