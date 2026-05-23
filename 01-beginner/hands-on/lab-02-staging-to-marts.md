# Lab 2 — Build a model from scratch

**Goal:** Add a new model that builds on `stg_orders` and `stg_customers`, see it appear in the DAG.

**Time:** ~25 min.

**You'll practice:** Writing a model, using `ref()`, choosing a materialization, re-running just the modified subgraph.

**Prereq:** Lab 1.

---

## Step 1 — Decide what to build

We want a model called `daily_revenue` — one row per day, with the dollar value of completed orders. It joins from `stg_orders` only.

## Step 2 — Write the model

Create `sample-project/models/marts/daily_revenue.sql`:

```sql
with orders as (
    select * from {{ ref('stg_orders') }}
)

select
    date_trunc('day', ordered_at)::date as order_date,
    count(*)                            as orders_count,
    sum(total_dollars)                  as gross_dollars,
    sum(case when status = 'completed' then total_dollars else 0 end) as completed_dollars
from orders
group by 1
order by 1
```

No `config()` block. It'll pick up `+materialized: table` from `dbt_project.yml`'s `marts:` config.

## Step 3 — Run only the new model

```bash
dbt run --select daily_revenue
```

dbt will refuse to build `daily_revenue` if `stg_orders` hasn't been built yet — actually wait, it won't refuse, but it'll fail at query time because `stg_orders` won't exist if you `dbt clean`'d. To be safe:

```bash
dbt run --select +daily_revenue
```

The `+` means "this model and all its ancestors." dbt now builds `stg_orders` first, then `daily_revenue`.

Inspect:

```bash
docker compose exec postgres psql -U dbt -d dbt -c \
  "select * from analytics_dev_marts.daily_revenue order by order_date;"
```

## Step 4 — Add a description and one test

Add to `sample-project/models/marts/_models.yml`:

```yaml
  - name: daily_revenue
    description: "One row per day with order count and gross/completed dollars."
    columns:
      - name: order_date
        tests: [not_null, unique]
      - name: gross_dollars
        tests:
          - dbt_utils.accepted_range:
              min_value: 0
```

(The second test uses `dbt_utils`, which the project already has via `packages.yml`.)

Run only the tests on this model:

```bash
dbt test --select daily_revenue
```

## Step 5 — See it in the lineage graph

```bash
dbt docs generate
dbt docs serve
```

Open [http://localhost:8080](http://localhost:8080). Click `daily_revenue`. You should see one upstream arrow from `stg_orders`. Ctrl-C to stop the server.

## Break it on purpose

1. Change `ref('stg_orders')` to `ref('orders_stg')` (wrong name). Run `dbt run --select +daily_revenue`. Observe: dbt errors at *parse* time saying the model `orders_stg` is not found. You never even hit Postgres.

2. Drop the `group by 1`. Run again. Observe: Postgres now complains — dbt forwards the warehouse error verbatim with file/line context.

3. Revert. Switch the model to `view`:
   ```sql
   {{ config(materialized='view') }}
   ```
   Re-run, then check the row count from psql. Same data. Then `update raw.orders set total_cents = 999 where order_id = 1001;` and re-query the view (without re-running dbt). Observe: a `view` reflects upstream changes immediately, a `table` would not.

## Checkpoint

1. Why does `dbt run --select +daily_revenue` work even if `stg_orders` wasn't built yet?
2. What's the difference between adding `+materialized: table` in `dbt_project.yml` and `{{ config(materialized='table') }}` in the model file?
3. After you change a model's SQL, do you need to re-run `dbt deps`? Why or why not?
4. What would happen if two models in the project had the same filename in different folders?

→ Next: [lab-03-tests-and-docs.md](lab-03-tests-and-docs.md)
