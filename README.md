# dbt-mastery

From zero to a tested, documented, CI-checked dbt project running against Postgres.

This module is opinionated, hands-on, and designed to be done in order. Read the lessons, run every lab. The end state: you can architect a dbt project, write incremental models, snapshots, tests, and macros, set up a slim CI pipeline, and read the artifacts dbt produces.

## Who it's for

| Tier | Who | Time |
|---|---|---|
| **01-beginner** | You've written SQL but never used dbt. | ~3 hours |
| **02-amateur** | You can write a dbt model and run it; want to go deeper on Jinja, incrementals, snapshots. | ~5 hours |
| **03-pro** | You've shipped dbt in production; want architecture, CI, observability patterns. | ~8 hours |

## Roadmap

```
                  ┌────────────────────────────────────────┐
                  │             dbt-mastery                │
                  └────────────────────────────────────────┘
                                   │
        ┌──────────────────────────┼──────────────────────────┐
        │                          │                          │
   01-beginner                02-amateur                   03-pro
   ─────────────              ─────────────              ─────────────
   what dbt is                materializations           architecture
   project shape              jinja + macros             testing strategy
   first model                incremental                slim CI
   sources + seeds            snapshots                  performance
   tests + docs               packages                   exposures/metrics
                                                         environments
                                                         observability

                          (every tier has 3 hands-on labs)
```

## What you'll have at the end

- A runnable dbt + Postgres stack ([sample-project/](sample-project/)) you can break and rebuild.
- The ability to read someone else's dbt project and tell whether it's healthy.
- A vocabulary for talking about the T in ELT — sources, refs, models, materializations, snapshots, tests, exposures.

## Start here

→ [01-beginner/README.md](01-beginner/README.md)

## Companion files

- [cheatsheet.md](cheatsheet.md) — commands and patterns grouped by what you're trying to do.
- [glossary.md](glossary.md) — every term defined in plain English.
- [sample-project/](sample-project/) — the runnable Postgres + dbt project the labs use.

## Prerequisites

- Python 3.10+ and `pip`.
- Docker Desktop (for the sample project's Postgres).
- Comfort with `SELECT … FROM … JOIN …` SQL.
- A text editor. VS Code with the dbt extension is nice but not required.
