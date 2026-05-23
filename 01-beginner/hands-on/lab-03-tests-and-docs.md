# Lab 3 — Make a test fail, then fix it

**Goal:** Internalize what tests actually do by intentionally breaking the data and watching tests catch it.

**Time:** ~20 min.

**You'll practice:** Generic tests, singular tests, reading test output, `dbt docs`.

**Prereq:** Labs 1–2.

---

## Step 1 — Run the existing tests and read the output

```bash
dbt test
```

You should see something like:

```
14 of 24 OK ... not_null_stg_orders_order_id ........... [PASS in 0.05s]
15 of 24 OK ... unique_stg_orders_order_id ............. [PASS in 0.06s]
...
```

Each test is a real SQL query. Find one of them in `target/compiled/mastery/models/staging/_models.yml/not_null_stg_orders_order_id.sql`. Open it. It's just:

```sql
select order_id from analytics_dev_staging.stg_orders where order_id is null
```

## Step 2 — Break the `unique` test

```bash
docker compose exec postgres psql -U dbt -d dbt -c \
  "insert into raw.orders values (1001, 1, '2024-05-01 11:00:00', 'placed', 1000);"
```

Now `raw.orders` has two rows with `order_id = 1001`. Rebuild + test:

```bash
dbt build
```

Watch the output. `stg_orders` builds, but `unique_stg_orders_order_id` fails. Critically: `fct_orders` is **skipped** — `dbt build` won't propagate downstream of failures.

The error message includes a `select * from <failures>` hint. Run that against Postgres to see which row caused it.

## Step 3 — Fix the data, re-run

```bash
docker compose exec postgres psql -U dbt -d dbt -c \
  "delete from raw.orders where order_id = 1001 and ordered_at = '2024-05-01 11:00:00';"

dbt build
```

Everything green.

## Step 4 — Write a singular test

You want to enforce: "no order should be completed before the customer signed up." Add `sample-project/tests/assert_orders_after_signup.sql`:

```sql
select
    o.order_id,
    o.customer_id,
    c.signed_up_at,
    o.ordered_at
from {{ ref('stg_orders') }} o
join {{ ref('stg_customers') }} c using (customer_id)
where o.ordered_at < c.signed_up_at
```

```bash
dbt test --select assert_orders_after_signup
```

Should pass. Now make it fail:

```bash
docker compose exec postgres psql -U dbt -d dbt -c \
  "update raw.customers set signed_up_at = '2099-01-01' where customer_id = 1;"

dbt build
```

Watch the singular test fail and downstream models skip. Revert:

```bash
docker compose exec postgres psql -U dbt -d dbt -c \
  "update raw.customers set signed_up_at = '2024-01-04 10:11:00' where customer_id = 1;"
```

## Step 5 — Add a description and view the docs

Edit `sample-project/models/marts/_models.yml`, add a description to `fct_orders`:

```yaml
  - name: fct_orders
    description: |
      One row per order. Incremental on ordered_at — only new/updated
      rows since the last run are written.
    columns:
      ...
```

```bash
dbt docs generate
dbt docs serve
```

Open the site. Click `fct_orders`. You should see your description, the column list with their tests, the compiled SQL, and a lineage graph showing arrows from `stg_orders` and `stg_customers`.

## Break it on purpose

1. Add a test `severity: warn` on a column you know has issues. Run `dbt test`. Observe: it reports a warning but exits 0.
2. Change `--fail-fast` behavior: `dbt build --fail-fast`. Re-introduce the duplicate `order_id`. Observe: dbt stops at the very first failure, instead of running all tests.
3. Generate docs with `dbt docs generate --no-compile`. Compare what's in `target/`. Catalog is the same but compiled SQL is missing. (This is what you want when your warehouse is slow and you just want the doc site updated.)

## Checkpoint

1. What's the difference between a generic test and a singular test?
2. Why does `dbt build` stop downstream models when a test fails, but `dbt run` + `dbt test` separately doesn't?
3. Where does dbt store the failing-row query for a failed test, and how do you tell it to keep failing rows in a table?
4. If you want a test to merely *warn* (not fail), how do you configure it?

→ Next: the beginner tier is complete. Read [../README.md](../README.md) for the checkpoint, then go to [02-amateur/](../../02-amateur/).
