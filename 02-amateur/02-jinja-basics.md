# 2. Jinja basics

## The one-sentence answer

Jinja is a templating language; in dbt, anything inside `{{ }}` is an expression that returns text, and anything inside `{% %}` is a statement that controls flow.

## The two delimiters

```jinja
{{ expression }}        -- prints something into the SQL
{% statement %}         -- does something but prints nothing
{# comment #}           -- ignored
```

Examples:

```sql
select * from {{ ref('stg_orders') }}              -- expression: prints the table name

{% set table_name = 'stg_orders' %}                -- statement: assigns a variable
select * from {{ ref(table_name) }}                -- expression: uses it
```

## The built-ins you'll actually use

```jinja
{{ ref('model_name') }}                 -- resolves to schema.model_name
{{ source('group', 'table') }}          -- resolves to source schema.table
{{ this }}                              -- the current model, fully qualified
{{ target.name }}                       -- 'dev', 'prod', 'ci'
{{ target.schema }}                     -- whatever the profile says
{{ var('start_date') }}                 -- reads vars from dbt_project.yml or CLI
{{ env_var('DBT_PASSWORD') }}           -- reads an env var
{{ run_started_at }}                    -- a datetime
{{ invocation_id }}                     -- UUID for this dbt run
```

## Vars — passing values in

In `dbt_project.yml`:

```yaml
vars:
  start_date: '2024-01-01'
```

In a model:

```sql
select * from {{ ref('fct_orders') }}
where ordered_at >= '{{ var("start_date") }}'
```

Override at the CLI:

```bash
dbt run --vars '{start_date: "2024-04-01"}'
```

Default if not set:

```jinja
{{ var('start_date', '2024-01-01') }}
```

## Control flow

```jinja
{% if target.name == 'prod' %}
  where ordered_at >= '2020-01-01'
{% else %}
  where ordered_at >= current_date - interval '30 days'
{% endif %}
```

In dev you build a tiny slice; in prod you build the full history.

Loops:

```jinja
{% set statuses = ['placed', 'shipped', 'completed'] %}

select
    order_id,
    {% for s in statuses %}
    sum(case when status = '{{ s }}' then 1 else 0 end) as {{ s }}_count
    {%- if not loop.last %},{% endif %}
    {% endfor %}
from {{ ref('stg_orders') }}
```

Compiled:

```sql
select
    order_id,
    sum(case when status = 'placed'   then 1 else 0 end) as placed_count,
    sum(case when status = 'shipped'  then 1 else 0 end) as shipped_count,
    sum(case when status = 'completed' then 1 else 0 end) as completed_count
from analytics_dev_staging.stg_orders
```

The dash in `{%- if not loop.last %}` strips whitespace — Jinja is whitespace-leaky by default.

## Whitespace control

```jinja
{% if x %}     leaves whitespace
{%- if x %}    strips whitespace before
{% if x -%}    strips whitespace after
{%- if x -%}   strips both sides
```

You'll mostly use `{%-` / `-%}` in templates that generate column lists.

## Inspecting compiled SQL

`dbt compile --select my_model` writes the rendered SQL to `target/compiled/.../my_model.sql`. **Read this file when something feels off.** The bug is almost always visible there.

## Common pitfalls

- Forgetting that Jinja runs first, *then* SQL runs. `{{ ref('x') }}` is gone by the time Postgres sees the query.
- Using Python-style truthiness on dbt objects. `{% if my_var %}` works for strings/numbers; for null checks use `{% if my_var is none %}`.
- Quoting around `{{ var('foo') }}` when `foo` is a number. Jinja prints whatever the value is — if it's `42`, the rendered SQL has `42` not `'42'`.

## What's next

Reusable Jinja: macros.

→ [03-macros.md](03-macros.md)
