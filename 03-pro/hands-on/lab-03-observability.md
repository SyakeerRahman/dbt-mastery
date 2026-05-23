# Lab 3 — Parse run_results.json into a fact table

**Goal:** Build the smallest possible "dbt observability" pipeline — persist `run_results.json` into Postgres, model it, query for slowest models.

**Time:** ~35 min.

**You'll practice:** Reading dbt artifacts, on-run-end hooks, building a fact from JSON.

**Prereq:** Pro lesson 7. Sample project running.

---

## Step 1 — Inspect what dbt drops

```bash
dbt build
```

Then:

```bash
python -c "import json; r = json.load(open('target/run_results.json')); print(list(r.keys()))"
```

Keys: `metadata`, `results`, `elapsed_time`, etc. Each item in `results` has `unique_id`, `status`, `execution_time`, and timing breakdowns. That's all we need.

## Step 2 — Create a raw landing table

We'll persist artifacts as rows into Postgres. Manually:

```bash
docker compose exec postgres psql -U dbt -d dbt -c "
create schema if not exists raw_dbt;
create table if not exists raw_dbt.run_results (
    invocation_id   text not null,
    run_started_at  timestamptz,
    project_name    text,
    node_id         text not null,
    node_name       text,
    resource_type   text,
    status          text,
    execution_time  numeric,
    rows_affected   numeric,
    payload         jsonb,
    inserted_at     timestamptz default now()
);
create index if not exists run_results_node_idx on raw_dbt.run_results (node_id);
create index if not exists run_results_started_idx on raw_dbt.run_results (run_started_at);
"
```

## Step 3 — Write a Python upload script

Create `sample-project/scripts/upload_run_results.py`:

```python
import json, os, sys
import psycopg2
import psycopg2.extras

path = sys.argv[1] if len(sys.argv) > 1 else "target/run_results.json"
with open(path) as f:
    payload = json.load(f)

meta = payload["metadata"]
invocation_id = meta["invocation_id"]
run_started_at = meta["generated_at"]
project_name = meta.get("project_name", "mastery")

rows = []
for r in payload["results"]:
    rows.append((
        invocation_id,
        run_started_at,
        project_name,
        r["unique_id"],
        r["unique_id"].split(".")[-1],
        r["unique_id"].split(".")[0],
        r["status"],
        r.get("execution_time"),
        (r.get("adapter_response") or {}).get("rows_affected"),
        json.dumps(r),
    ))

conn = psycopg2.connect(
    host="localhost", port=5432, user="dbt", password="dbt", dbname="dbt"
)
with conn, conn.cursor() as cur:
    psycopg2.extras.execute_values(
        cur,
        """
        insert into raw_dbt.run_results
            (invocation_id, run_started_at, project_name, node_id, node_name,
             resource_type, status, execution_time, rows_affected, payload)
        values %s
        """,
        rows,
    )
print(f"Inserted {len(rows)} rows for invocation {invocation_id}")
```

```bash
pip install psycopg2-binary
python sample-project/scripts/upload_run_results.py sample-project/target/run_results.json
```

You should now have a row per node from the last `dbt build`.

```bash
docker compose exec postgres psql -U dbt -d dbt -c \
  "select count(*), max(run_started_at) from raw_dbt.run_results;"
```

## Step 4 — Wire it as an on-run-end hook

You don't want to run the script manually. Add an `on-run-end` hook to `dbt_project.yml` that calls it. But hooks run SQL, not Python — so the integration is via:

**Option A** — a shell wrapper:

```bash
dbt build && python scripts/upload_run_results.py target/run_results.json
```

Use this. The complexity of triggering Python from a hook isn't worth it.

In CI / Airflow, you'd codify this as two sequential steps.

## Step 5 — Build a fact model on top

Add a source declaration `sample-project/models/observability/_sources.yml`:

```yaml
version: 2

sources:
  - name: raw_dbt
    schema: raw_dbt
    tables:
      - name: run_results
```

Then `sample-project/models/observability/fct_dbt_runs.sql`:

```sql
{{ config(materialized='view') }}

select
    invocation_id,
    run_started_at,
    project_name,
    node_id,
    node_name,
    resource_type,
    status,
    execution_time as duration_seconds,
    rows_affected
from {{ source('raw_dbt', 'run_results') }}
where resource_type in ('model', 'test', 'snapshot', 'seed')
```

```bash
dbt run --select fct_dbt_runs
```

## Step 6 — Query for slowest models

```bash
docker compose exec postgres psql -U dbt -d dbt -c "
select
    node_name,
    count(*) as runs,
    round(avg(duration_seconds)::numeric, 3) as avg_seconds,
    round(max(duration_seconds)::numeric, 3) as max_seconds
from analytics_dev.fct_dbt_runs
where resource_type = 'model'
group by 1
order by avg_seconds desc
limit 10;
"
```

Run `dbt build` a few more times (mix in a `--full-refresh`) and re-query. You now have the foundation: with N days of history, you can spot models trending slower.

## Step 7 — Detect status changes

```sql
select
    node_name,
    count(*) filter (where status = 'success') as successes,
    count(*) filter (where status = 'error')   as errors,
    count(*) filter (where status = 'fail')    as test_failures
from analytics_dev.fct_dbt_runs
group by 1
having count(*) filter (where status != 'success') > 0
order by errors desc, test_failures desc
```

This query is the heart of an observability dashboard. Add a row alert: "if any model has had >2 errors in the last 7 days, page on-call."

## Break it on purpose

1. Run `dbt build --select stg_orders --full-refresh`. Look at the duration vs an incremental run. The duration is the metric — `--full-refresh` should always be slower.
2. Introduce a test failure (insert a duplicate `order_id` like in beginner lab 3). Re-run the upload. Query the fact for `status = 'fail'`. You should see exactly one row per failing test.
3. Drop the `raw_dbt.run_results` table and rebuild. Observe what queries on `fct_dbt_runs` do (empty result, no error — view is still valid).

## Checkpoint

1. What's the difference between `manifest.json` and `run_results.json`, and which is the basis of slim CI?
2. Why is the upload step in this lab a separate Python script rather than an `on-run-end` hook?
3. What's one query you'd build on top of `fct_dbt_runs` that you couldn't build by tailing dbt's stdout?
4. If `dbt build` fails halfway through, what does `run_results.json` contain?

→ Pro tier complete. Read [../README.md](../README.md) for the checkpoint.
