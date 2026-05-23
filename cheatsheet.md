# dbt cheatsheet

Grouped by what you're trying to do, not alphabetical.

## Spin it up

```bash
python -m venv .venv
source .venv/bin/activate          # Windows: .venv\Scripts\activate
pip install dbt-postgres
docker compose up -d                # starts Postgres
dbt debug                           # confirms profile + connection
```

## Day-to-day

```bash
dbt run                             # build all models
dbt run --select staging            # build one folder
dbt run --select stg_orders+        # stg_orders and everything downstream
dbt run --select +fct_orders        # fct_orders and everything upstream
dbt run --select state:modified+    # changed models and their downstream (slim CI)

dbt test                            # run all tests
dbt test --select fct_orders        # tests on one model

dbt build                           # run + test + seed + snapshot, in DAG order
dbt build --select tag:nightly      # by tag

dbt seed                            # load CSVs from seeds/
dbt snapshot                        # build snapshots

dbt docs generate
dbt docs serve                      # browse at http://localhost:8080
```

## Inspecting

```bash
dbt ls                              # list resources in the project
dbt ls --resource-type model
dbt ls --select tag:daily

dbt compile --select stg_orders     # render Jinja to SQL without running
dbt show --select stg_orders        # preview rows
dbt parse                           # parse only — fast sanity check
```

## Selectors (the language)

```
my_model                            # one model
my_model+                           # my_model and descendants
+my_model                           # my_model and ancestors
+my_model+                          # both directions
@my_model                           # my_model + ancestors + descendants of ancestors
staging.*                           # everything in staging/
tag:nightly                         # by tag
config.materialized:incremental
source:raw.orders+                  # everything downstream of a source table
state:modified+                     # vs. a stored manifest (slim CI)
```

## Materializations

```sql
{{ config(materialized='view') }}            -- default, always fresh, no storage
{{ config(materialized='table') }}           -- rebuilt every run, fast to query
{{ config(materialized='incremental',        -- append/merge new rows only
          unique_key='order_id') }}
{{ config(materialized='ephemeral') }}       -- inlined as a CTE in downstream models
```

## Tests in schema.yml

```yaml
models:
  - name: stg_orders
    columns:
      - name: order_id
        tests:
          - not_null
          - unique
      - name: status
        tests:
          - accepted_values:
              values: ['placed', 'shipped', 'completed', 'returned']
      - name: customer_id
        tests:
          - relationships:
              to: ref('stg_customers')
              field: customer_id
```

## Recovery

```bash
dbt clean                           # delete target/ and dbt_packages/
dbt deps                            # reinstall packages from packages.yml
dbt debug                           # whole-config sanity check

dbt run --full-refresh              # rebuild incrementals from scratch
dbt run --fail-fast                 # stop at first failure
dbt --warn-error run                # treat warnings as errors (use in CI)
```

## Common configs

In `dbt_project.yml`:

```yaml
models:
  my_project:
    staging:
      +materialized: view
      +schema: staging
    marts:
      +materialized: table
      +schema: marts
```

## Most-used Jinja

```jinja
{{ ref('stg_orders') }}
{{ source('raw', 'orders') }}
{{ var('start_date') }}
{{ this }}                          -- the current model, fully qualified
{{ target.name }}                   -- 'dev', 'prod', etc.

{% if is_incremental() %}
  where updated_at > (select max(updated_at) from {{ this }})
{% endif %}
```
