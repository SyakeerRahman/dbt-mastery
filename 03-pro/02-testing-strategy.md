# 2. Testing strategy

## The one-sentence answer

Test what you'd be paged about, not everything — and tier the tests by severity so noisy assertions don't desensitize people to real failures.

## The hierarchy of tests

```
                  ┌──────────────────────────────┐
                  │  the four built-in generic   │  not_null, unique, accepted_values, relationships
                  ├──────────────────────────────┤
                  │  dbt_utils generics          │  expression_is_true, unique_combination_of_columns,
                  │                              │  accepted_range, mutually_exclusive_ranges
                  ├──────────────────────────────┤
                  │  dbt_expectations           │  expect_column_values_to_be_between, expect_table_columns_to_match_set
                  ├──────────────────────────────┤
                  │  singular tests              │  one-off assertions in tests/*.sql
                  ├──────────────────────────────┤
                  │  custom generic tests        │  your own reusable test macros
                  └──────────────────────────────┘
```

Start with built-ins. Add `dbt_utils` early. Reach for `dbt_expectations` when you need ML-grade data validation. Write custom generics when the same assertion repeats in 3+ places.

## What to test, by layer

**Sources:** the freshness check (`dbt source freshness`), `not_null` on the primary key, `unique` on the primary key. Maybe `relationships` to other sources. That's it. If you can't trust your sources, downstream tests are noise.

**Staging:** same as sources plus light data shape — `accepted_values` on statuses, simple range checks.

**Intermediate:** rarely test. They're consumed only by marts; mart tests catch issues.

**Marts:** test the **business invariants**. `lifetime_revenue >= 0`. `count of customers in fct = count in dim`. `sum of recognized_revenue per day matches what finance reports`.

Don't test that `customer_id is not null` on every layer — once at the staging layer is enough.

## Severity and thresholds

```yaml
- not_null:
    config:
      severity: warn
      error_if: ">100"           # error only if >100 nulls
      warn_if: ">10"             # warn at 10
```

This is the most under-used dbt feature. Real data has known-bad rows. A test that fires every day is a test no one looks at. Set realistic thresholds.

```yaml
- relationships:
    to: ref('dim_customers')
    field: customer_id
    config:
      severity: warn             # downgrade if upstream is occasionally late
```

## `store_failures` — see the bad rows

```yaml
- unique:
    config:
      store_failures: true
      schema: dbt_test_failures
```

Failing rows are saved to `dbt_test_failures.unique_stg_orders_order_id`. You can query them, join them back to source, look for patterns. This is how you debug a flaky test.

```bash
dbt test --store-failures           # turn it on for all tests at once
```

## Singular tests for business logic

A custom assertion that doesn't fit a generic:

```sql
-- tests/assert_finance_matches_warehouse.sql
with from_marts as (
    select date_trunc('day', ordered_at)::date as d,
           sum(recognized_revenue_dollars) as rev
    from {{ ref('fct_orders') }}
    where status = 'completed'
    group by 1
),
from_finance as (
    select order_date as d, daily_total as rev
    from {{ ref('finance_daily_close') }}
),
diff as (
    select f.d, abs(f.rev - w.rev) as delta
    from from_finance f join from_marts w using (d)
)
select * from diff where delta > 1.00
```

Returns failing rows: any day where dbt's numbers diverge from finance's by more than $1. This is the kind of test that prevents real outages.

## Custom generic tests

If you write the same singular test 3+ times, make it generic. Create `tests/generic/assert_positive.sql`:

```jinja
{% test positive(model, column_name) %}
    select * from {{ model }} where {{ column_name }} <= 0
{% endtest %}
```

Then use anywhere:

```yaml
columns:
  - name: total_dollars
    tests:
      - positive
```

## dbt_expectations highlights

```yaml
- dbt_expectations.expect_column_values_to_be_between:
    min_value: 0
    max_value: 100000
    row_condition: "status = 'completed'"

- dbt_expectations.expect_column_distinct_count_to_be_greater_than:
    value: 10

- dbt_expectations.expect_table_row_count_to_be_between:
    min_value: 100
    max_value: 1000000
```

For "is the data shaped like I expect" rather than "is this specific row valid."

## Running just the tests you care about

```bash
dbt test --select stg_orders                # all tests on this model
dbt test --select source:raw                # all source tests
dbt test --select severity:error            # only the hard ones
dbt test --select test_type:singular        # all singular tests
dbt test --select tag:critical              # tagged tests
```

## Common pitfalls

- Adding `not_null` to every column "to be safe." You'll get a column with one null in 6 months, and the team will start using `--exclude` reflexively.
- Testing the same invariant at every layer. Once is enough. Pick the most upstream point where the invariant must hold.
- Letting `store_failures` accumulate forever. The failure tables grow unbounded. Set a TTL or `dbt test --store-failures` in CI only.
- Singular tests against `current_date` that pass during the day and fail at midnight in a different timezone. Use a stable reference date or parameterize.

## What's next

The CI pattern that makes tests fast enough to run on every PR.

→ [03-ci-with-slim.md](03-ci-with-slim.md)
