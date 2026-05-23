# 03 — Pro

You'll learn how dbt is actually run in production: layered project architecture, real testing strategy, slim CI with `--defer`, performance tuning, exposures and metrics, environment isolation, and reading the artifacts dbt emits.

**You'll be able to:** lay out a 200-model project that someone else can navigate, design a testing strategy that catches real bugs without paging on noise, set up slim CI against a stored manifest, tune the slowest model in your DAG, and build an observability table from `run_results.json`.

## Prerequisites

- Tiers 1 and 2 complete.
- Sample project running.
- A second shell window helps (one to edit, one to query psql).

## Lessons

1. [Project architecture](01-project-architecture.md)
2. [Testing strategy](02-testing-strategy.md)
3. [CI with slim CI](03-ci-with-slim.md)
4. [Performance tuning](04-performance.md)
5. [Exposures, metrics, semantic layer](05-exposures-and-metrics.md)
6. [Environments and deploy](06-environments.md)
7. [Observability](07-observability.md)

## Labs

1. [Refactor into staging / intermediate / marts](hands-on/lab-01-refactor-layers.md)
2. [Simulate slim CI with state:modified+](hands-on/lab-02-slim-ci.md)
3. [Parse run_results.json into a fact table](hands-on/lab-03-observability.md)

## Checkpoint — you've finished the module when you can

- [ ] Sketch the staging / intermediate / marts layout for a project from a single conversation with stakeholders.
- [ ] Decide whether a given assertion belongs as a generic test, singular test, contract, or warn-level rule.
- [ ] Set up slim CI: stored manifest, `state:modified+`, `--defer`, isolated PR schemas.
- [ ] Identify the top-3 slowest models in a project from `run_results.json` and propose a fix for each.
- [ ] Declare exposures so lineage covers consumers, not just models.
- [ ] Configure dev/ci/prod targets with env-var-driven secrets and a `generate_schema_name` override.
- [ ] Persist `run_results.json` into the warehouse and query for regressions.

## Where to go from here

- Read the [dbt-labs/jaffle_shop](https://github.com/dbt-labs/jaffle_shop) and [dbt-labs/jaffle_shop_metrics](https://github.com/dbt-labs/jaffle_shop_metrics) reference projects.
- Try one of: dbt-snowflake, dbt-bigquery, dbt-duckdb — porting the sample project teaches the adapter layer.
- Install [Elementary](https://github.com/elementary-data/elementary) or [dbt-artifacts](https://github.com/brooklyn-data/dbt_artifacts) and replace the hand-built upload script from lab 3.
- Read the [dbt best-practices guide](https://docs.getdbt.com/best-practices). It's denser than this module — it'll land better now.
