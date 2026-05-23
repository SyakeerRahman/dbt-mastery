# Lab 3 — Snapshot a mutable source

**Goal:** Run a snapshot, mutate the source, run again, and verify SCD2 history is preserved.

**Time:** ~25 min.

**You'll practice:** `dbt snapshot`, `dbt_valid_from`/`dbt_valid_to`, querying "as of" a point in time.

**Prereq:** Amateur lab 2.

---

## Step 1 — Run the snapshot for the first time

The sample project already has `snapshots/customers_snapshot.sql`. First snapshot run captures the current state of `raw.customers`:

```bash
dbt snapshot
```

Inspect:

```bash
docker compose exec postgres psql -U dbt -d dbt -c \
  "select customer_id, customer_name := full_name, email,
          dbt_valid_from, dbt_valid_to
   from snapshots.customers_snapshot order by customer_id;"
```

(Or just `select * from snapshots.customers_snapshot;`)

All rows should have `dbt_valid_from` set (around now) and `dbt_valid_to` = NULL.

## Step 2 — Change a customer's email and re-snapshot

```bash
docker compose exec postgres psql -U dbt -d dbt -c \
  "update raw.customers
   set email = 'aisha.khan@new.com', updated_at = now()
   where customer_id = 1;"

dbt snapshot
```

```bash
docker compose exec postgres psql -U dbt -d dbt -c \
  "select customer_id, email, dbt_valid_from, dbt_valid_to
   from snapshots.customers_snapshot
   where customer_id = 1
   order by dbt_valid_from;"
```

You should now see **two rows** for customer 1: the old email (with `dbt_valid_to` set to when you updated) and the new email (`dbt_valid_to` NULL).

## Step 3 — Change a non-tracked field

The snapshot uses `strategy='timestamp'` on `updated_at`. That means *any* update to the row creates a new snapshot row, as long as `updated_at` changes.

```bash
docker compose exec postgres psql -U dbt -d dbt -c \
  "update raw.customers
   set country_code = 'SG', updated_at = now()
   where customer_id = 1;"

dbt snapshot
```

Now customer 1 has three rows. Different strategies behave differently — `strategy='check'` with `check_cols=['email']` would have ignored the country_code change.

## Step 4 — Demonstrate "as of" queries

What did customer 1 look like halfway between the first and second update?

```sql
select * from snapshots.customers_snapshot
where customer_id = 1
  and now() - interval '1 minute' >= dbt_valid_from
  and (now() - interval '1 minute' < dbt_valid_to or dbt_valid_to is null);
```

In real systems, you'd parameterize the timestamp.

## Step 5 — Build a "current customers" model

Add `sample-project/models/marts/dim_customers_current.sql`:

```sql
select
    customer_id,
    full_name as customer_name,
    email,
    country_code,
    dbt_valid_from as effective_from
from {{ ref('customers_snapshot') }}
where dbt_valid_to is null
```

```bash
dbt run --select dim_customers_current
docker compose exec postgres psql -U dbt -d dbt -c \
  "select count(*) from analytics_dev_marts.dim_customers_current;"
```

→ Should be 8 (one row per current customer).

## Step 6 — Hard-delete a customer

```bash
docker compose exec postgres psql -U dbt -d dbt -c \
  "delete from raw.customers where customer_id = 8;"

dbt snapshot
docker compose exec postgres psql -U dbt -d dbt -c \
  "select customer_id, email, dbt_valid_from, dbt_valid_to
   from snapshots.customers_snapshot
   where customer_id = 8;"
```

Because the snapshot config has `invalidate_hard_deletes=True`, the open row for customer 8 now has `dbt_valid_to` set. Without that config, the deletion would have been invisible.

## Break it on purpose

1. Drop the snapshot table (`drop table snapshots.customers_snapshot;` from psql). Run `dbt snapshot` again. Observe: dbt rebuilds it as if it were a first run — you lost history.
2. Change `strategy` to `'check'` with `check_cols=['email']`. Re-snapshot. Modify only `country_code` on a row. Re-snapshot. Observe: no new row is created (only email changes are tracked).
3. Remove `invalidate_hard_deletes`. Hard-delete a customer. Re-snapshot. Observe the difference — the row's `dbt_valid_to` stays NULL.

## Checkpoint

1. Why are snapshots stored in their own schema, separate from `analytics_*`?
2. What's the difference between `strategy='timestamp'` and `strategy='check'`, and when would you pick check?
3. If a row's `dbt_valid_to` is NULL, what does that mean?
4. How would you write a query that returns "the most recent email for each customer", using only the snapshot table?

→ Next: amateur tier complete. Read [../README.md](../README.md) for the checkpoint, then go to [03-pro/](../../03-pro/).
