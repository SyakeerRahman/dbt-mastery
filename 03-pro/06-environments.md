# 6. Environments and deploy patterns

## The one-sentence answer

"Environment" in dbt means a `target` in `profiles.yml` — each target points at a different schema (or database), and you switch with `dbt run --target prod`.

## The three you need

```yaml
mastery:
  target: dev
  outputs:
    dev:
      type: postgres
      schema: "analytics_dev_{{ env_var('USER') }}"
      ...
    ci:
      type: postgres
      schema: "analytics_ci"
      ...
    prod:
      type: postgres
      database: warehouse_prod
      schema: analytics
      threads: 16
      ...
```

- **dev** — your laptop. Schema includes your username so you don't collide with teammates.
- **ci** — the PR builder. Schema is per-PR (or per-job), torn down after.
- **prod** — the scheduled production run. Often a different database entirely.

## Per-developer dev schemas

Without isolation, two developers running `dbt run` step on each other. Fix:

```yaml
dev:
  schema: "dev_{{ env_var('USER') }}"
```

Now Alice's models go into `dev_alice`, Bob's into `dev_bob`. They never collide.

For CI:

```yaml
ci:
  schema: "ci_pr_{{ env_var('GITHUB_PR_NUMBER', 'local') }}"
```

Drop the schema after the PR closes (separate workflow job).

## `generate_schema_name` — controlling the final name

We saw this in amateur lab 2. By default dbt builds into `{target.schema}_{custom_schema}`. So a model in `marts/` with `+schema: marts` lands in `analytics_dev_marts`.

In prod you usually want the bare custom name (`marts`, not `analytics_prod_marts`). Override:

```jinja
{% macro generate_schema_name(custom_schema_name, node) -%}
    {%- set default_schema = target.schema -%}
    {%- if target.name == 'prod' and custom_schema_name is not none -%}
        {{ custom_schema_name | trim }}
    {%- elif custom_schema_name is none -%}
        {{ default_schema }}
    {%- else -%}
        {{ default_schema }}_{{ custom_schema_name | trim }}
    {%- endif -%}
{%- endmacro %}
```

Result:
- dev: `dev_alice_staging`, `dev_alice_marts`
- ci: `ci_pr_123_staging`, `ci_pr_123_marts`
- prod: `staging`, `marts`

## What lives where

| Environment | Sources | Tests run when | Materialization overrides |
|---|---|---|---|
| dev | full or sampled | on demand | sometimes views to skip table builds |
| ci | sampled (loaded by CI) or deferred to prod | on every PR | same as prod |
| prod | full | on schedule + on failure | as configured |

## Sampling in dev

If prod has 10B rows and dev has the same source, your `dbt run` will take forever. Sample:

```sql
{% if target.name == 'dev' %}
    where ordered_at >= current_date - interval '30 days'
{% endif %}
```

Or use vars:

```sql
where ordered_at >= '{{ var("dev_start_date", "2024-01-01") }}'
```

In `dbt_project.yml`:

```yaml
vars:
  dev_start_date: "{{ (modules.datetime.date.today() - modules.datetime.timedelta(days=30)).isoformat() }}"
```

Then `dbt run` is fast in dev, correct in prod.

## Promotion patterns

**Option A: branch-based.** `main` is prod, feature branches go through CI to dev. Merge to main triggers a prod deploy. Simple, mainstream.

**Option B: dual-environment.** `main` → staging environment (a copy of prod schema), promoted to prod after a soak period. Used by teams that have caught too many bad deploys.

**Option C: blue/green.** Build a full parallel set of tables, swap a view pointer when ready. Heavy-weight, but lets you roll back instantly.

For most teams, A is enough. Add B once you've had a "prod was broken for an hour because a PR snuck through" incident.

## Secrets

Never commit credentials to `profiles.yml`. Use env vars:

```yaml
prod:
  password: "{{ env_var('DBT_PROD_PASSWORD') }}"
```

In CI: GitHub Actions Secrets, GitLab CI variables, etc.

In dev: a local `.env` file (gitignored) loaded into the shell:

```bash
set -a; source .env; set +a; dbt run
```

## Deploying prod

dbt is just a CLI. "Deploying prod" means running `dbt build --target prod` on a schedule. Options:

- **dbt Cloud** — paid, hosted, includes scheduler + UI + semantic layer.
- **Airflow / Dagster / Prefect** — your existing orchestrator runs `dbt build` as a task. Most common in larger orgs.
- **GitHub Actions on a cron** — fine for small teams.
- **Cron + a VM** — fine for very small teams. Just write the systemd unit.

The orchestrator's job: schedule, retry, alert, log. dbt does the work.

## Common pitfalls

- Sharing a dev schema across the team. Every `dbt run` overwrites everyone else's work. Always include `env_var('USER')` in dev schema.
- Storing prod credentials in a checked-in `profiles.yml`. Use env vars.
- Setting `target: prod` as the default in `profiles.yml`. One slip and you've rebuilt prod from your laptop. Default to `dev`. Make `prod` an explicit `--target prod`.
- Running `dbt run --full-refresh --target prod` because something looked weird. Triple-check before doing destructive things in prod. Add a CI guard.

## What's next

Now that everything is deployed, watch it.

→ [07-observability.md](07-observability.md)
