# 5. Exposures, metrics, and the semantic layer

## The one-sentence answer

Exposures declare downstream consumers of your models (dashboards, ML models, notebooks); metrics declare reusable, single-source-of-truth business measurements that BI tools can query through dbt's semantic layer.

## Exposures — closing the loop

Without exposures, dbt's lineage stops at the warehouse. Add them and the docs show what *uses* your models.

```yaml
# models/marts/finance/exposures.yml
version: 2

exposures:
  - name: weekly_revenue_dashboard
    type: dashboard
    maturity: high
    url: https://looker.company.com/dashboards/123
    description: "Used by the CFO every Monday at 9am standup."
    depends_on:
      - ref('fct_orders')
      - ref('dim_customers')
    owner:
      name: Lina Wong
      email: lina@company.com
```

Types: `dashboard`, `notebook`, `analysis`, `ml`, `application`.

Maturity: `low`, `medium`, `high`. Used to tag how mission-critical the consumer is.

## What exposures unlock

```bash
dbt build --select +exposure:weekly_revenue_dashboard
```

Builds everything the dashboard needs. Useful when:

- A backfill is being run for a specific report.
- You want to test all upstream of a critical consumer.
- A new team member asks "what feeds this dashboard?" — `dbt ls --select +exposure:foo`.

In `dbt docs serve`, exposures show up as terminal nodes in the lineage graph. They make ownership explicit.

## Metrics — define once, query everywhere

dbt's semantic layer lets you define a metric in YAML and query it from BI tools:

```yaml
# models/marts/finance/semantic_models.yml
version: 2

semantic_models:
  - name: orders
    model: ref('fct_orders')
    entities:
      - name: order
        type: primary
        expr: order_id
      - name: customer
        type: foreign
        expr: customer_id
    dimensions:
      - name: ordered_at
        type: time
        type_params:
          time_granularity: day
      - name: status
        type: categorical
    measures:
      - name: gross_revenue
        agg: sum
        expr: total_dollars
      - name: completed_revenue
        agg: sum
        expr: recognized_revenue_dollars

metrics:
  - name: revenue
    label: "Revenue"
    type: simple
    type_params:
      measure: completed_revenue
  - name: average_order_value
    type: ratio
    type_params:
      numerator: completed_revenue
      denominator: order_count
```

Then in a BI tool that supports the dbt semantic layer (Hex, Mode, Tableau via dbt Cloud Semantic Layer, etc.), an analyst queries `revenue by month` and gets consistent numbers regardless of who joined what.

## Why this is worth setting up

The recurring nightmare in analytics: "marketing says revenue is $1.2M, finance says $1.18M, the dashboard says $1.21M." Three people wrote three SQL queries, each with a slightly different join or filter.

A metric defined once eliminates that drift. Anyone querying `revenue` gets the same SQL underneath.

## The reality of adoption

The dbt semantic layer is younger than the rest of dbt. It works, it's evolving, and the BI integrations are still patchy. Practical path:

1. Add **exposures** today. They're zero-cost and immediately useful.
2. Define **a few high-value metrics** (revenue, customer count, churn). Don't try to convert your whole BI layer.
3. Wait until your BI tool has a solid semantic layer integration before going deeper. Many teams stop after step 2.

## Owner field — actually fill it in

Every exposure should have an `owner`. When the dashboard breaks, you know who to ping.

```yaml
owner:
  name: Lina Wong
  email: lina@company.com
```

Convention: the `owner` is the human who maintains the *consumer* (the dashboard), not the dbt code.

## Selectors that work with exposures

```bash
dbt ls --select exposure:*                           # all exposures
dbt ls --select +exposure:weekly_revenue_dashboard   # everything upstream
dbt build --select +exposure:weekly_revenue_dashboard
dbt test --select +exposure:weekly_revenue_dashboard
```

The last one is gold: "test everything that feeds the CEO's dashboard."

## Common pitfalls

- Declaring exposures and then never updating them when dashboards move. They turn into ghost references. Treat them as code — review them in PRs that touch dashboards.
- Defining metrics for things that aren't actually disputed across teams. Pick the metrics that have caused arguments. Those are the ones worth a single source of truth.
- Putting exposures in a single `exposures.yml` at the project root. Co-locate them with the marts they reference (`marts/finance/exposures.yml`).

## What's next

Where dev, prod, and CI live in the warehouse — and how to keep them apart.

→ [06-environments.md](06-environments.md)
