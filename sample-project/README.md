# sample-project

A runnable dbt + Postgres project. Every lab in [01-beginner/](../01-beginner/), [02-amateur/](../02-amateur/), and [03-pro/](../03-pro/) points at this directory.

## What's inside

```
sample-project/
├── docker-compose.yaml          # Postgres on localhost:5432
├── init/01_seed.sql             # raw.customers / raw.orders inserted at container start
├── dbt_project.yml              # project config
├── profiles.yml                 # connects to the Postgres above
├── packages.yml                 # dbt_utils
├── models/
│   ├── staging/
│   │   ├── _sources.yml         # declares raw.customers, raw.orders
│   │   ├── _models.yml          # describes + tests staging models
│   │   ├── stg_customers.sql
│   │   └── stg_orders.sql
│   └── marts/
│       ├── _models.yml
│       ├── dim_customers.sql
│       └── fct_orders.sql       # incremental
├── seeds/
│   ├── _seeds.yml
│   └── country_codes.csv        # iso2 → country_name lookup
├── snapshots/
│   └── customers_snapshot.sql   # SCD2 on raw.customers
├── macros/
│   └── cents_to_dollars.sql
├── tests/
│   └── assert_positive_order_totals.sql
└── .github/workflows/ci.yml
```

## Quickstart

```bash
docker compose up -d

python -m venv .venv
source .venv/bin/activate            # Windows: .venv\Scripts\activate
pip install dbt-postgres

export DBT_PROFILES_DIR=.             # Windows: $env:DBT_PROFILES_DIR="."

dbt deps
dbt seed
dbt run
dbt test
dbt snapshot
```

You should now have, in the `analytics_dev` schema of the `dbt` database:

- `stg_customers`, `stg_orders` (views)
- `dim_customers`, `fct_orders` (tables; `fct_orders` is incremental)
- `country_codes` (seed)
- `customers_snapshot` (in `snapshots` schema)

## Inspecting from psql

```bash
docker compose exec postgres psql -U dbt -d dbt
\dn                                   -- list schemas
\dt analytics_dev.*                   -- list tables in the dbt-built schema
select count(*) from analytics_dev.fct_orders;
```

## Tearing it down

```bash
docker compose down -v                # -v wipes the volume — fresh seed next time
```

## Troubleshooting

**`dbt debug` fails with "could not connect"** → Postgres isn't up yet. `docker compose ps` and wait until it says `healthy`.

**Seeds load but models can't find `raw.customers`** → The init script only runs on a *fresh* volume. `docker compose down -v` then `up -d` again.

**`profiles.yml not found`** → `DBT_PROFILES_DIR=.` must be set in the shell you're running `dbt` from.

**Port 5432 already in use** → Stop your local Postgres, or change the host port in `docker-compose.yaml` (e.g. `"5433:5432"`) and update `profiles.yml` to match.
