# 01 — Beginner

You'll learn what dbt actually does, how a project is laid out, and the core workflow: write a `SELECT`, get a tested table. By the end of this tier you can read a small dbt project, run it, add a model, add tests, and serve the docs.

**You'll be able to:** sketch the file layout of a dbt project from scratch, write a new model that builds on existing ones, add `not_null`/`unique`/`relationships` tests, and explain to a teammate what `ref()` does and why it matters.

## Prerequisites

- Comfortable with `SELECT … FROM … JOIN … GROUP BY` SQL.
- A terminal, a text editor, Docker Desktop installed.
- The [sample-project/](../sample-project/) is running. (Lab 1 walks through this.)

## Lessons

1. [What dbt is](01-what-is-dbt.md)
2. [Project anatomy](02-project-anatomy.md)
3. [Your first model](03-your-first-model.md)
4. [Sources and seeds](04-sources-and-seeds.md)
5. [Tests and docs](05-tests-and-docs.md)

## Labs

1. [Spin up Postgres + dbt and run the project](hands-on/lab-01-spin-up-and-run.md)
2. [Build a model from scratch](hands-on/lab-02-staging-to-marts.md)
3. [Make a test fail, then fix it](hands-on/lab-03-tests-and-docs.md)

## Checkpoint — you're ready for Tier 2 when you can

- [ ] Run `dbt debug`, `dbt deps`, `dbt seed`, `dbt build` from memory and explain what each does.
- [ ] Write a new model that joins two `ref()`'d upstreams, set its materialization, and add at least three tests.
- [ ] Explain the difference between a source, a seed, a model, and a snapshot.
- [ ] Make a test intentionally fail, read the failure message, and fix the underlying data.
- [ ] Open `dbt docs serve` and navigate the lineage graph.
- [ ] Use selectors: `+model`, `model+`, `tag:foo`, `staging.*`.

→ Continue to [02-amateur/](../02-amateur/README.md).
