# 1. Project architecture

## The one-sentence answer

A healthy dbt project has three layers — `staging/`, `intermediate/`, `marts/` — and a strict naming convention so anyone can predict where a model is from its name alone.

## The three-layer model

```
raw sources ──► staging ──► intermediate ──► marts ──► (BI tools, exposures)
                  view       ephemeral         table
```

**staging/** — one model per source table. Renames, casts, light cleaning. No joins. Materialized as `view`.

```
models/staging/<source_name>/stg_<source>__<table>.sql
```

**intermediate/** — multi-step transformations that more than one mart needs. Joins, aggregations, pivots. Materialized as `ephemeral` or `view`. Optional layer; skip it if a mart only consumes from staging.

```
models/intermediate/int_<entity>_<verb>.sql
```

Examples: `int_orders_pivoted_to_users.sql`, `int_payments_with_refunds.sql`.

**marts/** — business-facing tables. One per business process or entity. Materialized as `table` (or `incremental` if large).

```
models/marts/<domain>/<fct|dim>_<entity>.sql
```

Examples: `marts/finance/fct_orders.sql`, `marts/marketing/dim_customers.sql`.

## Naming conventions that pay off

| Prefix | Meaning | Materialization |
|---|---|---|
| `stg_` | staging — one per source table | view |
| `int_` | intermediate — reusable transforms | ephemeral / view |
| `dim_` | dimension — entity-level, who/what | table |
| `fct_` | fact — event-level, when/how-much | table or incremental |
| `mrt_` | "mart" miscellaneous (rare) | table |

Consistency > cleverness. Once people learn the prefixes, they can navigate a 500-model project.

## One concern per model

A mart that joins 12 tables and has 80 columns is a code smell. Break it up:

- `int_customer_lifetime_value.sql` does the revenue rollup.
- `int_customer_engagement.sql` does the activity rollup.
- `dim_customers.sql` joins them.

Each intermediate model is independently testable and reviewable.

## `dbt_project.yml` config by layer

```yaml
models:
  mastery:
    staging:
      +materialized: view
      +schema: staging
      +tags: ['staging']
    intermediate:
      +materialized: ephemeral
      +schema: intermediate
      +tags: ['intermediate']
    marts:
      +materialized: table
      +schema: marts
      +tags: ['marts']
      finance:
        +tags: ['finance']
      marketing:
        +tags: ['marketing']
```

Now `dbt build --select tag:finance` runs only finance-domain models.

## Sources live next to their staging

Convention: one `_sources.yml` per source group, in the staging folder for that source.

```
models/staging/
├── stripe/
│   ├── _sources.yml          # declares source('stripe', ...)
│   ├── stg_stripe__charges.sql
│   └── stg_stripe__customers.sql
└── shopify/
    ├── _sources.yml
    └── ...
```

This makes it obvious which sources feed which staging models, and `dbt build --select source:stripe+` cleanly rebuilds the whole branch.

## Folders mirror selectors

`dbt run --select staging.stripe.*` works because of the folder structure. Plan your folders for selectability.

## Anti-patterns

- **Flat `models/` directory.** Once you have 30+ models, you can't navigate it. Layer immediately.
- **Marts that `ref()` other marts in a chain.** That's an intermediate model in disguise. Promote it.
- **`stg_` models that join.** Staging is one-source. If you're joining, you're in the intermediate layer.
- **Bare table names without prefix.** `customers.sql` could be raw or processed. Always prefix.

## Common pitfalls

- Adding an `intermediate/` layer "for completeness" with no actual reused logic. If a mart's only consumer is one mart, there's no `int_`. Just inline.
- Moving from a flat project to layered one in a single PR. Do it incrementally: pick one mart, refactor its lineage, ship. Repeat.
- Putting per-domain tags on every model individually instead of in `dbt_project.yml`. Tags should be inherited, not sprinkled.

## What's next

A real testing strategy, not just `not_null` everywhere.

→ [02-testing-strategy.md](02-testing-strategy.md)
