# 5. Tests and docs

## The one-sentence answer

Tests are SQL queries that fail if they return rows; docs are a generated site built from your YAML descriptions plus the warehouse catalog.

## Tests — the four you'll use 90% of the time

In a `.yml` file next to your models:

```yaml
# models/staging/_models.yml
version: 2

models:
  - name: stg_orders
    columns:
      - name: order_id
        tests:
          - not_null
          - unique
      - name: customer_id
        tests:
          - not_null
          - relationships:
              to: ref('stg_customers')
              field: customer_id
      - name: status
        tests:
          - accepted_values:
              values: ['placed', 'shipped', 'completed', 'returned']
```

These are **generic tests**. They are macros that compile to `SELECT … WHERE … condition violated`. A test "passes" if zero rows come back.

```bash
dbt test
dbt test --select stg_orders
```

What dbt actually runs for `not_null` on `order_id` is roughly:

```sql
select order_id from analytics_dev_staging.stg_orders where order_id is null
```

If that returns any rows, the test fails and dbt prints them.

## Singular tests — one-off assertions

A `.sql` file in `tests/`:

```sql
-- tests/assert_positive_order_totals.sql
select order_id, total_dollars
from {{ ref('fct_orders') }}
where total_dollars <= 0
```

Same contract: returns rows → test fails. Use these when the question is too specific for a generic test.

## dbt build — the right command for daily work

```bash
dbt build
```

Runs **models, tests, seeds, snapshots** in DAG order. If `stg_orders` fails its tests, `dbt build` won't bother building `fct_orders` downstream. This is almost always what you want over `dbt run` + `dbt test`.

## Docs

```yaml
models:
  - name: stg_orders
    description: "One row per order. `status` transitions placed → shipped → completed (or returned)."
    columns:
      - name: order_id
        description: "Primary key. Surrogate from the application."
        tests: [not_null, unique]
```

Then:

```bash
dbt docs generate         # writes catalog.json + manifest.json
dbt docs serve            # serves a site at http://localhost:8080
```

You get:

- A searchable list of every model, source, seed, snapshot.
- The description and column docs you wrote.
- The lineage graph (clickable).
- The compiled SQL for every model.

This is the single most underrated dbt feature. Use it.

## Severity and where_clause

By default a test failure is an error. Tone it down:

```yaml
columns:
  - name: shipping_address
    tests:
      - not_null:
          config:
            severity: warn
            warn_if: ">10"
            error_if: ">100"
```

Filter what gets tested:

```yaml
- not_null:
    where: "status != 'cancelled'"
```

## Common pitfalls

- Treating tests as documentation. They're not — they fail loud. A nice-to-know assertion belongs as `severity: warn`, not as a hard error that blocks the build.
- Forgetting to commit the YAML file. Tests are defined in yml, not in the model SQL — you can ship a model without ever testing it.
- Letting test failures linger as `--exclude tag:flaky`. Either fix the data, weaken the test, or delete it.

## What's next

Time to actually run all of this. Three labs:

→ [hands-on/lab-01-spin-up-and-run.md](hands-on/lab-01-spin-up-and-run.md)
