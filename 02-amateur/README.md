# 02 — Amateur

You'll go deeper on how dbt actually builds things: the four materializations, Jinja control flow, macros, incremental models, and snapshots. By the end you can debug compiled SQL, build large fact tables incrementally, and capture history of mutable source tables.

**You'll be able to:** pick the right materialization for a model, read and write Jinja templates, author macros (including overriding dbt's own), build a correct incremental model with `unique_key` and late-arriving handling, and design a snapshot for any mutable source.

## Prerequisites

- Tier 1 complete and its checkpoint cleared.
- The sample project running (`docker compose ps` shows healthy Postgres).

## Lessons

1. [Materializations deep dive](01-materializations.md)
2. [Jinja basics](02-jinja-basics.md)
3. [Macros](03-macros.md)
4. [Incremental models](04-incremental-models.md)
5. [Snapshots](05-snapshots.md)

## Labs

1. [Take a model incremental](hands-on/lab-01-go-incremental.md)
2. [Write a macro and override dbt's own](hands-on/lab-02-write-a-macro.md)
3. [Snapshot a mutable source](hands-on/lab-03-snapshot-the-source.md)

## Checkpoint — you're ready for Tier 3 when you can

- [ ] Choose between `view` / `table` / `incremental` / `ephemeral` for a model and justify the choice.
- [ ] Write an incremental model with the right `unique_key` and `is_incremental()` filter on a real `updated_at` column.
- [ ] Author a macro that calls `adapter.dispatch` for cross-warehouse support.
- [ ] Override `generate_schema_name` to control where dev/prod models land.
- [ ] Design a snapshot, pick `timestamp` vs `check` strategy, and reason about `invalidate_hard_deletes`.
- [ ] Read `target/compiled/...` to debug an unexpected query.

→ Continue to [03-pro/](../03-pro/README.md).
