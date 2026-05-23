# 3. CI with slim CI

## The one-sentence answer

Slim CI compares your branch's manifest to production's, builds only the models that changed (plus their downstream), and defers everything else to the production database.

## Why it matters

A full `dbt build` on a 500-model project takes 20 minutes. On every PR. With 50 PRs a day that's 16 hours of compute. Slim CI cuts a typical PR to under 2 minutes.

## How `state:modified+` works

```bash
dbt build --select state:modified+ --defer --state ./prod-manifest/
```

dbt parses the current project, loads the production `manifest.json` from `./prod-manifest/`, diffs them, and picks the models whose:

- SQL changed
- config changed
- column tests changed
- upstream sources changed

The `+` adds everything downstream. `--defer` tells dbt: "for `ref()`s I'm not rebuilding, point them at the production tables instead of dev."

## The pieces

1. **Production manifest.** After every successful `dbt run` in prod, save `target/manifest.json` somewhere (S3, GCS, GitHub Actions artifact). That's the baseline for diffing.

2. **CI runs `dbt build --select state:modified+ --defer --state path/to/prod`.**

3. **CI uses a sandbox schema.** Each PR builds into its own schema (e.g. `analytics_ci_pr_123`). The schema is dropped after the PR closes.

## A minimal `ci.yml` (GitHub Actions)

```yaml
name: dbt CI

on:
  pull_request:
    paths: ["sample-project/**"]

jobs:
  dbt-build:
    runs-on: ubuntu-latest
    services:
      postgres: ...           # same as the sample project's CI
    defaults:
      run:
        working-directory: sample-project
    env:
      DBT_PROFILES_DIR: .
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-python@v5
        with: { python-version: "3.11" }
      - run: pip install dbt-postgres==1.8.*

      - name: Seed raw
        run: |
          sudo apt-get install -y postgresql-client
          PGPASSWORD=dbt psql -h localhost -U dbt -d dbt -f init/01_seed.sql

      - name: Download prod manifest
        uses: actions/download-artifact@v4
        with:
          name: prod-manifest
          path: ./prod-manifest
        continue-on-error: true

      - run: dbt deps
      - run: dbt seed --target ci
      - name: Build only changed
        run: |
          if [ -f ./prod-manifest/manifest.json ]; then
            dbt build --select state:modified+ --defer --state ./prod-manifest --target ci --fail-fast
          else
            dbt build --target ci --fail-fast
          fi
```

The "first-run" fallback is important: when there's no prod manifest yet (first deploy), do a full build.

## Defer in more detail

Without `--defer`, dbt would refuse to build a model whose upstream isn't in your dev schema. With it, dbt rewrites the unbuild `ref()`s to point at prod's tables:

```sql
-- you changed: fct_orders.sql
-- you did NOT change: stg_orders.sql
-- with --defer, fct_orders compiles to:
select * from analytics_prod_staging.stg_orders
```

Caveat: your CI Postgres needs **read access to the prod warehouse**, or you mock it. In single-warehouse setups (one Postgres for everything) this just works. In multi-warehouse setups (CI on its own DB, prod on another) you can't actually defer — you'd have to seed the CI DB with prod data or full-build.

## CI tasks you should run

```bash
dbt deps
dbt build --select state:modified+ --defer --state ./prod-manifest --fail-fast
dbt test --select state:modified+ --defer --state ./prod-manifest    # if not via dbt build
dbt source freshness                                                  # cheap, run always
```

Plus parse-time linting:

```bash
dbt parse                            # catches Jinja errors without warehouse round-trip
sqlfluff lint models/                # style + best practices
```

## What `state:modified+` *doesn't* catch

- Behavior changes in macros. dbt compares macro source, but if a macro's behavior depends on a runtime var, you can't be sure from a static diff. Set `--state` based on full re-parsing or use `state:modified.macros+`.
- Data-only changes. A seed CSV that grew from 100 to 100k rows changes the data but not the manifest. Tag seeds and rebuild seeds explicitly in CI when they change.
- Tests on unchanged models that depend on changed data. If only `stg_orders` changed but a test on `fct_orders` would now fail because `stg_orders` shape shifted, slim CI catches it via the `+` downstream.

## Manifest comparison commands

```bash
dbt ls --select state:modified --state ./prod-manifest      # what changed?
dbt ls --select state:modified+ --state ./prod-manifest     # what's downstream?
dbt ls --select state:modified.body --state ./prod-manifest # SQL-only diffs
dbt ls --select state:modified.configs --state ./prod-manifest
```

Useful for PR comments — post the list of affected models so reviewers know the blast radius.

## Common pitfalls

- Forgetting to upload the post-merge manifest. CI runs against a stale baseline. PRs look "smaller" than they are.
- Slim CI plus `--full-refresh`. They don't compose well — `--full-refresh` ignores incremental skip logic, so a slim CI with `--full-refresh` rebuilds the whole downstream. Drop one or the other.
- Sharing the dev schema across PRs. PR 1's `stg_orders` collides with PR 2's. Use a per-PR schema, parameterized via `target.schema` and `generate_schema_name`.
- Treating CI green as "safe to merge" while CI doesn't actually build the downstream. Always use `state:modified+` (with the `+`), never bare `state:modified`.

## What's next

When CI is fast and tests are sound, the next bottleneck is real-world performance.

→ [04-performance.md](04-performance.md)
