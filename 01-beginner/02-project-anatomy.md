# 2. Project anatomy

## The one-sentence answer

A dbt project is a folder with a `dbt_project.yml` at the top and `models/` underneath; the warehouse connection lives separately in `profiles.yml`.

## The two files you can't avoid

```
my_project/
├── dbt_project.yml      ← in the repo. Project-level config.
└── (somewhere)/profiles.yml   ← warehouse credentials. Often NOT in the repo.
```

`dbt_project.yml` names the project and tells dbt where things live:

```yaml
name: 'mastery'
profile: 'mastery'              # which entry in profiles.yml to use

model-paths: ["models"]
seed-paths: ["seeds"]
snapshot-paths: ["snapshots"]
macro-paths: ["macros"]

models:
  mastery:                      # the project name again
    staging:
      +materialized: view
    marts:
      +materialized: table
```

`profiles.yml` says how to reach the warehouse:

```yaml
mastery:
  target: dev
  outputs:
    dev:
      type: postgres
      host: localhost
      port: 5432
      user: dbt
      password: dbt
      dbname: dbt
      schema: analytics_dev
      threads: 4
```

dbt looks for `profiles.yml` in `~/.dbt/` by default. To keep it next to the project, set `DBT_PROFILES_DIR=.` in the shell.

## The standard folders

```
my_project/
├── dbt_project.yml
├── profiles.yml             # optional location
├── packages.yml             # third-party packages (dbt_utils, etc.)
├── models/                  # .sql files — the heart of the project
│   ├── staging/
│   └── marts/
├── seeds/                   # small CSVs you want as tables
├── snapshots/               # SCD2 captures
├── macros/                  # reusable Jinja
├── tests/                   # singular tests
├── analyses/                # ad-hoc SQL, not materialized
└── target/                  # compiled SQL + artifacts. Gitignored.
```

You won't use all of these on day one. `models/` and a few yml files are 80% of the work.

## What `dbt debug` proves

```bash
dbt debug
```

It checks: is the project parseable? is the profile valid? can we open a connection to the warehouse? If this passes, you're ready to `dbt run`.

## Where things land in the warehouse

By default, dbt builds models into the schema you configured (above: `analytics_dev`). You can override per-folder:

```yaml
models:
  mastery:
    staging:
      +schema: staging        # builds into analytics_dev_staging
    marts:
      +schema: marts          # builds into analytics_dev_marts
```

The actual schema name is `{profile_schema}_{custom_schema}` by default. (You can change that behavior with a `generate_schema_name` macro, but not today.)

## Common pitfalls

- `profiles.yml` checked into git with real credentials. Use env vars: `password: "{{ env_var('DBT_PASSWORD') }}"`.
- `target/` checked into git. It's regenerated on every run — gitignore it.
- Confusing the *project schema* (what the model writes to) with the *source schema* (where raw data lives).

## What's next

Writing your first model and running it.

→ [03-your-first-model.md](03-your-first-model.md)
