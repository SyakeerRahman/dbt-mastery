# 7. Observability

## The one-sentence answer

Every dbt run drops machine-readable artifacts into `target/`; observability is the practice of parsing those artifacts over time to answer "is the project healthy?"

## The four artifacts

```
target/
├── manifest.json        — every node, every config, every dependency
├── run_results.json     — per-node timing + status from the last run
├── catalog.json         — types and row counts from `dbt docs generate`
└── sources.json         — freshness check results from `dbt source freshness`
```

These are the input to every dbt observability tool. Knowing what's in them means you can build your own.

## `run_results.json` — the workhorse

```json
{
  "results": [
    {
      "unique_id": "model.mastery.fct_orders",
      "status": "success",
      "execution_time": 0.42,
      "timing": [
        {"name": "compile", "started_at": "...", "completed_at": "..."},
        {"name": "execute", "started_at": "...", "completed_at": "..."}
      ],
      "adapter_response": {"code": "SELECT 14", "rows_affected": 14}
    },
    ...
  ]
}
```

Mine it with `jq`:

```bash
jq '.results[] | select(.status != "success") | .unique_id' \
   target/run_results.json

jq '[.results[] | {id: .unique_id, time: .execution_time}] | sort_by(.time) | reverse | .[0:10]' \
   target/run_results.json
```

The first lists failures. The second is the top 10 slowest models. Both are the basis for SLO dashboards.

## Persist artifacts over time

Every `dbt run` produces a fresh `run_results.json`. To see trends, save them.

Pattern: after each prod run, upload to S3 with a timestamped key:

```bash
aws s3 cp target/run_results.json \
   s3://my-bucket/dbt-artifacts/prod/$(date +%Y-%m-%d-%H%M)/run_results.json
```

Then a daily job loads them into a `dbt_artifacts.run_results` table — and you can query "model X's average duration over the last 7 days."

## `dbt_artifacts` — the package

[Brooklyn Data's `dbt_artifacts`](https://github.com/brooklyn-data/dbt_artifacts) automates the above. Install:

```yaml
# packages.yml
packages:
  - package: brooklyn-data/dbt_artifacts
    version: 2.6.0
```

It defines models (`fct_dbt__model_executions`, `dim_dbt__models`, etc.) that consume your warehouse-stored artifacts. Set up an `on-run-end` hook to write artifacts to the warehouse:

```yaml
# dbt_project.yml
on-run-end:
  - "{{ dbt_artifacts.upload_results(results) }}"
```

Now every `dbt run` records itself. You can query "which models have failed in the last 7 days" with normal SQL.

## Elementary — out-of-the-box observability

[Elementary](https://www.elementary-data.com/) is a dbt package + Python CLI. After install:

```bash
pip install elementary-data
edr report
```

It generates an HTML dashboard showing run history, test failures, anomaly detection, freshness. Reasonable choice if you want observability without building it.

## Anomaly detection on data

The next layer beyond "did the run succeed" is "is the data plausible." dbt tests catch hard violations; anomaly detection catches drift.

```yaml
- elementary.volume_anomalies                  # row count drift
- elementary.freshness_anomalies               # update lag drift
- elementary.column_anomalies:
    column_anomalies:
      - null_count
      - missing_percent
```

These run as dbt tests, but compare against historical baselines stored by elementary.

## Source freshness alerts

```bash
dbt source freshness
```

Outputs `target/sources.json`. Parse it:

```bash
jq '.results[] | select(.status == "error") | .unique_id' target/sources.json
```

Wire that into your alerting (Slack webhook, PagerDuty) and you'll know when upstream pipelines fail before the dashboards do.

## What to alert on

In rough order of importance:

1. **Source freshness errors.** Means upstream is dead. Always alert.
2. **Test errors** (not warnings). Data is wrong. Page someone.
3. **Run failures.** The build broke. Page someone.
4. **Duration regressions.** A model took 5× longer than its rolling average. Investigate before it becomes a real problem.
5. **Test warnings.** Track but don't page. Weekly review.

Don't alert on every single warning. Alert fatigue is real.

## A minimal dashboard

If you don't want to install elementary, the SQL is straightforward. Once you've loaded `run_results.json` into a table:

```sql
select
    date_trunc('day', run_started_at)::date as run_date,
    unique_id,
    avg(execution_time) as avg_seconds,
    max(execution_time) as max_seconds,
    count(*) filter (where status = 'error') as error_count
from dbt_artifacts.model_runs
where run_started_at >= current_date - 30
group by 1, 2
order by 1, 3 desc
```

Stick that in Metabase. You now have a dbt observability dashboard.

## `dbt run-operation` for ad-hoc queries

For things that don't fit a model:

```bash
dbt run-operation list_failing_tests --args '{since: "2024-04-01"}'
```

The operation is a macro:

```jinja
{% macro list_failing_tests(since) %}
    {% set sql %}
        select unique_id, message
        from dbt_artifacts.test_runs
        where status = 'fail' and run_started_at >= '{{ since }}'
    {% endset %}
    {% set results = run_query(sql) %}
    {% do results.print_table() %}
{% endmacro %}
```

Useful for one-off audits and as a "kitchen sink" for things you'd otherwise script in Python.

## Common pitfalls

- Treating `target/` as ephemeral. It's a goldmine. Persist it.
- Building a custom observability stack before trying elementary or `dbt_artifacts`. Most teams reinvent both. Don't.
- Alerting on every warning, every duration spike, every freshness warning. Three days in, no one is reading the Slack channel.
- Forgetting that `manifest.json` is the canonical reference for your project's structure. If you ever need to diff two versions of your project, diff manifests, not git.

## What's next

The labs. Refactor a project, set up slim CI, and parse run artifacts.

→ [hands-on/lab-01-refactor-layers.md](hands-on/lab-01-refactor-layers.md)
