# Lab 1 — Spin up Postgres + dbt and run the project

**Goal:** Get the sample project running on your machine and see actual tables appear in Postgres.

**Time:** ~20 min.

**You'll practice:** docker compose, dbt install, `dbt debug`, `dbt run`, inspecting the warehouse.

**Prereq:** Docker Desktop installed and running. Python 3.10+.

---

## Step 1 — Start Postgres

From the repo root:

```bash
cd sample-project
docker compose up -d
docker compose ps
```

You should see `dbt-mastery-postgres` with status `healthy`. The init script in `init/01_seed.sql` ran exactly once on first boot — it created `raw.customers` and `raw.orders`.

Verify:

```bash
docker compose exec postgres psql -U dbt -d dbt -c "select count(*) from raw.customers;"
```

→ `8`.

## Step 2 — Install dbt

```bash
python -m venv .venv
source .venv/bin/activate           # Windows PowerShell: .venv\Scripts\Activate.ps1
pip install dbt-postgres
```

```bash
dbt --version
```

You should see `dbt-core` and `dbt-postgres` listed.

## Step 3 — Point dbt at the project

dbt looks for `profiles.yml` in `~/.dbt/` by default. The sample project ships one in the repo, so:

```bash
export DBT_PROFILES_DIR=.            # Windows PowerShell: $env:DBT_PROFILES_DIR="."
```

Then:

```bash
dbt debug
```

Every line should say `OK`. If "connection test" fails, Postgres isn't ready — `docker compose ps` and wait.

## Step 4 — Install package dependencies

```bash
dbt deps
```

Pulls `dbt_utils` into `dbt_packages/`. (You won't use it yet — but the project declares it.)

## Step 5 — Seed, run, test

```bash
dbt seed
dbt run
dbt test
```

Watch the output. You should see two views (`stg_customers`, `stg_orders`), two tables (`dim_customers`, `fct_orders`), and one seed (`country_codes`) all build, and then every test pass.

## Step 6 — Look at what dbt built

```bash
docker compose exec postgres psql -U dbt -d dbt
```

Inside `psql`:

```sql
\dn                                          -- list schemas
select count(*) from analytics_dev_marts.fct_orders;
select * from analytics_dev_marts.dim_customers limit 3;
\q
```

You should see 13 orders and 8 customers, each with `lifetime_orders`, `lifetime_revenue_dollars`, and `country_name`.

## Break it on purpose

1. Open [sample-project/models/staging/stg_orders.sql](../../sample-project/models/staging/stg_orders.sql). Change `total_cents` to `total_centz`. Run `dbt run --select stg_orders`. Observe the error: the warehouse complains, but dbt also tells you exactly which model and line.
2. Revert. Now change the model to select from `{{ ref('does_not_exist') }}`. Run again. Observe: this fails at *parse* time, before any SQL is sent. dbt knows the DAG.
3. Revert. Stop Postgres (`docker compose stop`). Run `dbt debug`. Observe the connection failure message.

## Checkpoint

1. What's the difference between `dbt run` and `dbt build`?
2. Where does `dbt seed` look for files, and how often does it run?
3. Two ways `dbt run --select stg_orders+` differs from `dbt run --select +stg_orders`?
4. Why is `DBT_PROFILES_DIR=.` needed for this project but not for most online tutorials?

→ Next: [lab-02-staging-to-marts.md](lab-02-staging-to-marts.md)
