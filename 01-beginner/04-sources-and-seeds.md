# 4. Sources and seeds

## The one-sentence answer

**Sources** are tables that arrived in your warehouse from somewhere else (declare them so dbt knows); **seeds** are CSVs in your repo that dbt loads as tables.

## Sources — declaring what's already there

Raw tables loaded by Fivetran (or your init script, in the sample project) live in a schema like `raw`. Tell dbt about them in a YAML file:

```yaml
# models/staging/_sources.yml
version: 2

sources:
  - name: raw
    database: dbt
    schema: raw
    tables:
      - name: customers
      - name: orders
```

Then reference them in models:

```sql
select * from {{ source('raw', 'customers') }}
```

That compiles to `from raw.customers`, and dbt now considers your staging model dependent on the source table.

### Why bother — vs `from raw.customers` directly

- **Lineage.** `dbt docs` shows the source upstream.
- **Selectors.** `dbt build --select source:raw.customers+` rebuilds everything downstream of that source.
- **Tests.** You can attach `not_null` / `unique` / `relationships` tests to source columns.
- **Freshness.** `dbt source freshness` warns when source data is stale.

### Source freshness

```yaml
sources:
  - name: raw
    tables:
      - name: orders
        loaded_at_field: ordered_at
        freshness:
          warn_after: { count: 12, period: hour }
          error_after: { count: 24, period: hour }
```

```bash
dbt source freshness
```

Catches "the ingestion job is dead" before your dashboards do.

## Seeds — small CSVs as tables

For small, mostly-static lookup tables, just commit a CSV:

```csv
# seeds/country_codes.csv
country_code,country_name
MY,Malaysia
US,United States
NG,Nigeria
```

```bash
dbt seed
```

Loads it as a table. Then `ref` it like any model:

```sql
select c.customer_name, cc.country_name
from {{ ref('stg_customers') }} c
left join {{ ref('country_codes') }} cc using (country_code)
```

### What seeds are NOT for

- Large datasets. CSVs read row-by-row into INSERT statements. Anything over a few thousand rows belongs in the raw layer, ingested properly.
- Frequently-changing data. If it changes more than once a week, it doesn't belong in git.

Rule of thumb: country codes, status mappings, category hierarchies → seeds. Customer records → not seeds.

## Column types for seeds

dbt infers types from the CSV. To force them:

```yaml
# seeds/_seeds.yml
version: 2

seeds:
  - name: country_codes
    config:
      column_types:
        country_code: varchar(2)
        country_name: varchar(64)
```

## Common pitfalls

- Putting a 100k-row CSV in `seeds/`. `dbt seed` will take forever, and git will hate the diff.
- Forgetting to re-`dbt seed` after editing the CSV. Seeds aren't part of `dbt run`.
- Declaring a source for a table that doesn't actually exist in the warehouse. `dbt run` fails at query time, not at parse time.

## What's next

Making sure your models actually contain what you think they do.

→ [05-tests-and-docs.md](05-tests-and-docs.md)
