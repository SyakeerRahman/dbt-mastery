# Lab 1 — Take a model incremental

**Goal:** Watch a model go from full-rebuild to incremental and see the difference in what dbt sends to Postgres.

**Time:** ~30 min.

**You'll practice:** `is_incremental()`, `unique_key`, `--full-refresh`, reading compiled SQL.

**Prereq:** Beginner tier complete; sample project running.

---

## Step 1 — Confirm the starting state

`fct_orders` is *already* incremental in the sample project. To make this lab meaningful, let's flip it back temporarily.

Edit `sample-project/models/marts/fct_orders.sql`. Replace the config block with:

```sql
{{ config(materialized='table') }}
```

And delete the `{% if is_incremental() %} ... {% endif %}` block.

```bash
dbt run --select fct_orders
docker compose exec postgres psql -U dbt -d dbt -c \
  "select count(*) from analytics_dev_marts.fct_orders;"
```

→ `13`.

## Step 2 — Watch the rebuild every time

Run twice in a row. Check the timing in dbt's output. Each run does a full `create table as select`. With 13 rows that's instant. Imagine it's 13 billion.

```bash
dbt run --select fct_orders
dbt run --select fct_orders
```

## Step 3 — Flip it to incremental

Restore the original config + filter:

```sql
{{
    config(
        materialized='incremental',
        unique_key='order_id',
        on_schema_change='append_new_columns'
    )
}}

with orders as (
    select * from {{ ref('stg_orders') }}

    {% if is_incremental() %}
        where ordered_at > (select coalesce(max(ordered_at), '1900-01-01') from {{ this }})
    {% endif %}
),

customers as (
    select customer_id, country_code from {{ ref('stg_customers') }}
)

select
    o.order_id,
    o.customer_id,
    c.country_code,
    o.ordered_at,
    o.status,
    o.total_dollars,
    case when o.status = 'completed' then o.total_dollars else 0 end as recognized_revenue_dollars
from orders o
left join customers c using (customer_id)
```

First run — full refresh (no table exists yet, `is_incremental()` is false):

```bash
dbt run --select fct_orders --full-refresh
```

Inspect what dbt compiled and ran:

```bash
cat target/compiled/mastery/models/marts/fct_orders.sql
```

You'll see the `where` clause is **absent** — confirming first-run behavior.

## Step 4 — Insert a new order, run incrementally

```bash
docker compose exec postgres psql -U dbt -d dbt -c \
  "insert into raw.orders values
   (1014, 2, '2024-05-15 12:00:00', 'completed', 5000);"

dbt run --select fct_orders
cat target/compiled/mastery/models/marts/fct_orders.sql
```

Now the compiled SQL **has** the filter:

```
where ordered_at > (select coalesce(max(ordered_at), '1900-01-01') from analytics_dev_marts.fct_orders)
```

Verify only one row was processed:

```bash
docker compose exec postgres psql -U dbt -d dbt -c \
  "select count(*) from analytics_dev_marts.fct_orders;"
```

→ `14`.

## Step 5 — Update an existing order, see merge behavior

```bash
docker compose exec postgres psql -U dbt -d dbt -c \
  "update raw.orders set total_cents = 99999 where order_id = 1001;"

dbt run --select fct_orders
docker compose exec postgres psql -U dbt -d dbt -c \
  "select order_id, total_dollars from analytics_dev_marts.fct_orders where order_id = 1001;"
```

What did you expect? What did you get?

→ The filter on `ordered_at > max(ordered_at)` skips this row entirely. The update is invisible to `fct_orders`. This is the late-arriving-data problem.

## Step 6 — Switch to updated_at-based incremental

The sample doesn't have an `updated_at` on orders. Add one to the source:

```bash
docker compose exec postgres psql -U dbt -d dbt -c \
  "alter table raw.orders add column updated_at timestamp default now();
   update raw.orders set updated_at = ordered_at;
   update raw.orders set updated_at = now() where order_id = 1001;"
```

In `stg_orders.sql`, pass `updated_at` through. Then in `fct_orders.sql`, change the incremental filter:

```sql
{% if is_incremental() %}
    where updated_at > (select coalesce(max(updated_at), '1900-01-01') from {{ this }})
{% endif %}
```

Also add `updated_at` to the model's SELECT.

```bash
dbt run --select fct_orders --full-refresh        -- schema changed; need a rebuild
dbt run --select fct_orders                       -- incremental again
```

Now updates to existing orders show up.

## Break it on purpose

1. Remove `unique_key`. Update an existing order. Run incrementally. Observe: duplicate rows for `order_id = 1001`.
2. Restore `unique_key`. Change `on_schema_change` to `'fail'`. Add a new column to the model SELECT. Run without `--full-refresh`. Observe the failure.
3. Run `dbt run --select fct_orders --full-refresh` and time it. Then run without `--full-refresh`. Compare. Imagine the table is 1,000× larger.

## Checkpoint

1. What does `is_incremental()` return on the very first run, and why?
2. Why is `unique_key` almost always required even though dbt doesn't force you to set it?
3. Name two situations where you'd run with `--full-refresh`.
4. What's the difference between `incremental_strategy='merge'` and `'append'`, and when would you choose `append`?

→ Next: [lab-02-write-a-macro.md](lab-02-write-a-macro.md)
