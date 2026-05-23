# Lab 2 — Slim CI with state:modified+

**Goal:** Implement the slim-CI pattern locally — save a "prod manifest," then build only the changes.

**Time:** ~25 min.

**You'll practice:** `state:modified+`, `--defer`, manifest comparison, simulating CI.

**Prereq:** Pro lab 1.

---

## Step 1 — Capture the current state as "prod"

```bash
cd sample-project
dbt build --target dev          # makes sure everything's built and clean
mkdir -p ./prod-manifest
cp target/manifest.json ./prod-manifest/
```

This stand-in `./prod-manifest/manifest.json` is what would normally live in S3 / a CI artifact.

## Step 2 — Make a tiny change

Open `models/marts/dim_customers.sql`. Add a column:

```sql
select
    c.customer_id,
    c.customer_name,
    upper(c.email) as email_upper,         -- new column
    ...
```

## Step 3 — See what dbt thinks changed

```bash
dbt ls --select state:modified --state ./prod-manifest
```

You should see `model.mastery.dim_customers` (and only that).

Now the downstream:

```bash
dbt ls --select state:modified+ --state ./prod-manifest
```

You should see `dim_customers` and `dim_top_customers` (if you made it in Lab 1).

## Step 4 — Build only the diff

```bash
dbt build --select state:modified+ --state ./prod-manifest --fail-fast
```

dbt builds the changed model and downstream only. Untouched upstreams (`stg_customers`, `stg_orders`, `int_customer_order_history`) are not rebuilt — because they're not in the selected set.

But wait — what if your dev schema didn't have `stg_orders` because you `dbt clean`'d? Try it:

```bash
dbt clean
docker compose exec postgres psql -U dbt -d dbt -c \
  "drop schema if exists analytics_dev_staging cascade;
   drop schema if exists analytics_dev_intermediate cascade;
   drop schema if exists analytics_dev_marts cascade;"

dbt build --select state:modified+ --state ./prod-manifest --fail-fast
```

Watch it fail: `dim_customers` references `stg_customers` which doesn't exist in dev. That's where `--defer` comes in.

## Step 5 — Add --defer

In a multi-database setup (CI db ≠ prod db), `--defer` doesn't help — you'd need cross-DB queries. In our single-Postgres setup, we can simulate by making "prod" a different schema. Edit `profiles.yml` to add:

```yaml
mastery:
  outputs:
    prod:
      type: postgres
      host: localhost
      port: 5432
      user: dbt
      password: dbt
      dbname: dbt
      schema: analytics_prod
      threads: 4
```

Build everything to prod:

```bash
dbt build --target prod
```

Now refresh the prod manifest:

```bash
cp target/manifest.json ./prod-manifest/
```

Back in dev, drop dev again:

```bash
docker compose exec postgres psql -U dbt -d dbt -c \
  "drop schema if exists analytics_dev_staging cascade;
   drop schema if exists analytics_dev_intermediate cascade;
   drop schema if exists analytics_dev_marts cascade;"
```

Now build with `--defer`:

```bash
dbt build --select state:modified+ --state ./prod-manifest --defer --target dev --fail-fast
```

Watch what dbt does: for unbuild refs, it rewrites them to point at the prod schema. So `dim_customers` (in dev) reads `stg_customers` from prod.

Verify in compiled SQL:

```bash
grep -h "from analytics" target/compiled/mastery/models/marts/dim_customers.sql
```

You should see `analytics_prod_staging.stg_customers` — referenced from prod, even though we're targeting dev.

## Step 6 — Time savings

Measure with a totally-unchanged run vs a slim run:

```bash
time dbt build --target dev                                                  # full
time dbt build --select state:modified+ --state ./prod-manifest --target dev # slim
```

With 13 rows the difference is microscopic. Now imagine each model takes 30 seconds.

## Step 7 — Wire it into the project's CI

Open `.github/workflows/ci.yml`. Add a slim-CI variant:

```yaml
      - name: Build only changed (with defer)
        if: hashFiles('prod-manifest/manifest.json') != ''
        run: dbt build --select state:modified+ --state ./prod-manifest --defer --target ci --fail-fast

      - name: Build full (first-time setup)
        if: hashFiles('prod-manifest/manifest.json') == ''
        run: dbt build --target ci --fail-fast
```

You'd also need a separate job/workflow that uploads `target/manifest.json` to an artifact named `prod-manifest` after every successful prod run.

## Break it on purpose

1. Delete `./prod-manifest/manifest.json` and rerun the slim build. Observe: dbt errors that `--state` was given but the path is empty.
2. Modify a *macro* and rerun `dbt ls --select state:modified+`. Observe: dbt picks up downstream of the macro change too.
3. Change only a YAML description (no SQL, no config). Rerun `state:modified`. Observe: dbt does not consider doc-only changes as modifications. (Use `state:modified.body` to be even stricter; use `state:modified.contract` to require schema contract changes.)

## Checkpoint

1. What's the difference between `state:modified` and `state:modified+`, and why does slim CI use the `+` version?
2. What does `--defer` actually rewrite in the compiled SQL?
3. If a model's macro changes but the model's SQL doesn't, does `state:modified` pick it up?
4. Why is uploading `manifest.json` after a successful prod run a critical step in this pattern?

→ Next: [lab-03-observability.md](lab-03-observability.md)
