# Lab 1 — Refactor into staging / intermediate / marts

**Goal:** Take the sample project's flat-ish mart (`dim_customers`) and refactor it through an intermediate layer.

**Time:** ~30 min.

**You'll practice:** Project layering, intermediate models, ephemeral materialization, lineage inspection.

**Prereq:** Tiers 1 and 2 complete.

---

## Step 1 — Audit the current mart

Open `sample-project/models/marts/dim_customers.sql`. Notice it does three things:

1. Aggregates orders to customer-level (lifetime orders, revenue, first/last order).
2. Joins seed-based country names.
3. Joins all of the above onto the customer master record.

That's three concerns in one model. We'll split it.

## Step 2 — Create the intermediate folder

```bash
mkdir -p sample-project/models/intermediate
```

Add to `dbt_project.yml`:

```yaml
models:
  mastery:
    staging:
      +materialized: view
      +schema: staging
    intermediate:
      +materialized: ephemeral
      +schema: intermediate
    marts:
      +materialized: table
      +schema: marts
```

## Step 3 — Extract the order rollup

`sample-project/models/intermediate/int_customer_order_history.sql`:

```sql
with orders as (
    select * from {{ ref('stg_orders') }}
)

select
    customer_id,
    min(ordered_at)                                                as first_order_at,
    max(ordered_at)                                                as most_recent_order_at,
    count(*)                                                       as lifetime_orders,
    sum(case when status = 'completed' then total_dollars else 0 end) as lifetime_revenue_dollars
from orders
group by 1
```

## Step 4 — Simplify the mart

Replace `dim_customers.sql` with:

```sql
with customers as (
    select * from {{ ref('stg_customers') }}
),

order_history as (
    select * from {{ ref('int_customer_order_history') }}
),

countries as (
    select * from {{ ref('country_codes') }}
)

select
    c.customer_id,
    c.customer_name,
    c.email,
    c.country_code,
    countries.country_name,
    c.signed_up_at,
    coalesce(oh.lifetime_orders, 0)            as lifetime_orders,
    coalesce(oh.lifetime_revenue_dollars, 0)   as lifetime_revenue_dollars,
    oh.first_order_at,
    oh.most_recent_order_at
from customers c
left join order_history oh   using (customer_id)
left join countries          using (country_code)
```

The mart is now a flat join — one job, easy to review.

## Step 5 — Build and inspect

```bash
dbt run --select +dim_customers
```

Check what dbt compiled `dim_customers` into:

```bash
cat target/compiled/mastery/models/marts/dim_customers.sql
```

Because `int_customer_order_history` is ephemeral, its SQL is *inlined* as a CTE. There's no `int_customer_order_history` table in your warehouse.

Verify:

```bash
docker compose exec postgres psql -U dbt -d dbt -c \
  "select count(*) from analytics_dev_intermediate.int_customer_order_history;"
```

→ Postgres errors: the table doesn't exist. Ephemeral has no warehouse presence.

## Step 6 — Promote to view, see the difference

In the file, add:

```sql
{{ config(materialized='view') }}
```

```bash
dbt run --select int_customer_order_history
docker compose exec postgres psql -U dbt -d dbt -c \
  "select count(*) from analytics_dev_intermediate.int_customer_order_history;"
```

→ 8. The view exists. Now `dbt compile dim_customers` shows a clean `select * from analytics_dev_intermediate.int_customer_order_history` — no inlining.

When you'd choose view-vs-ephemeral: **if more than one downstream consumes it, view. If exactly one, ephemeral.**

## Step 7 — Add a second consumer

`sample-project/models/marts/dim_top_customers.sql`:

```sql
with order_history as (
    select * from {{ ref('int_customer_order_history') }}
),

customers as (
    select * from {{ ref('stg_customers') }}
)

select c.customer_id, c.customer_name, oh.lifetime_revenue_dollars
from customers c
join order_history oh using (customer_id)
where oh.lifetime_revenue_dollars > 100
order by oh.lifetime_revenue_dollars desc
```

```bash
dbt run --select +dim_top_customers
dbt docs generate && dbt docs serve
```

Open the lineage graph. `int_customer_order_history` now feeds two marts. Each is small and focused.

## Break it on purpose

1. Switch `int_customer_order_history` back to ephemeral with two consumers. Inspect the compiled SQL for both marts. Observe: the CTE is duplicated in each — the work runs twice.
2. Add a third consumer. Run timings. Compare to a `view` materialization at three consumers. (For 13 rows you won't see it, but conceptually it's 3× the compute.)
3. Add `+schema: my_intermediate` to one specific intermediate model overriding the project-level config. Run, check the warehouse, confirm the per-model override won.

## Checkpoint

1. What does an ephemeral materialization actually create in the warehouse?
2. When would you prefer `view` over `ephemeral` for an intermediate model?
3. Why is "one mart depends on another mart" a refactoring smell, and what's the fix?
4. If you had 50 intermediate models, how would you organize them on disk?

→ Next: [lab-02-slim-ci.md](lab-02-slim-ci.md)
