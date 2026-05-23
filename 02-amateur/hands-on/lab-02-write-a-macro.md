# Lab 2 — Write a macro and override dbt's own

**Goal:** Build a small macro from scratch, then override `generate_schema_name` to control where models land per environment.

**Time:** ~30 min.

**You'll practice:** Authoring macros, calling them, overriding dbt internals, reading compiled output.

**Prereq:** Amateur lab 1.

---

## Step 1 — Write a `pretty_name` macro

Suppose we want a consistent way to turn a snake_case column into a Title Case label for downstream BI.

Create `sample-project/macros/pretty_name.sql`:

```jinja
{% macro pretty_name(column_name) %}
    initcap(replace({{ column_name }}, '_', ' '))
{% endmacro %}
```

Use it in `dim_customers.sql`:

```sql
select
    customer_id,
    customer_name,
    {{ pretty_name('country_code') }} as country_code_pretty,
    ...
```

```bash
dbt compile --select dim_customers
cat target/compiled/mastery/models/marts/dim_customers.sql
```

You should see the rendered `initcap(replace(country_code, '_', ' '))`.

```bash
dbt run --select dim_customers
docker compose exec postgres psql -U dbt -d dbt -c \
  "select customer_id, country_code, country_code_pretty from analytics_dev_marts.dim_customers limit 5;"
```

## Step 2 — Make the macro warehouse-agnostic

`initcap` exists in Postgres and Snowflake but not in BigQuery (which has `INITCAP` via a UDF or you'd use `regexp_replace`). dbt's `adapter.dispatch` mechanism solves this.

Rewrite `pretty_name.sql`:

```jinja
{% macro pretty_name(column_name) %}
    {{ return(adapter.dispatch('pretty_name')(column_name)) }}
{% endmacro %}

{% macro default__pretty_name(column_name) %}
    initcap(replace({{ column_name }}, '_', ' '))
{% endmacro %}

{% macro bigquery__pretty_name(column_name) %}
    initcap(replace({{ column_name }}, '_', ' '))   -- bigquery has initcap too
{% endmacro %}
```

`dispatch` picks `bigquery__pretty_name` when `target.type == 'bigquery'`, otherwise falls back to `default__pretty_name`. You won't see a difference on Postgres, but the pattern matters for portability.

## Step 3 — Override `generate_schema_name`

By default, dbt builds models into `{profile_schema}_{custom_schema}`. So `staging` lands in `analytics_dev_staging`. That's fine for dev. In prod, you probably want bare `staging`, not `analytics_prod_staging`.

dbt's default schema-name generator lives at `dbt/include/global_project/macros/get_custom_name/get_custom_schema.sql`. We override it.

Create `sample-project/macros/get_custom_schema.sql`:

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

Now in `prod`, models in `staging/` land in schema `staging`; in `dev`, they still land in `analytics_dev_staging`.

Test it by simulating prod:

```bash
dbt run --target dev --select stg_customers
docker compose exec postgres psql -U dbt -d dbt -c "\dn" | grep -i staging
```

Then add a `prod` target temporarily in `profiles.yml`:

```yaml
mastery:
  outputs:
    prod:
      type: postgres
      host: localhost
      port: 5432
      user: dbt
      password: dbt
      dbname: dbt
      schema: analytics_prod
      threads: 4
```

```bash
dbt run --target prod --select stg_customers
docker compose exec postgres psql -U dbt -d dbt -c "\dn"
```

You should now see `staging` (bare), not `analytics_prod_staging`. The macro changed dbt's behavior without modifying dbt itself.

## Step 4 — Use `log()` to debug

Add a debug line to `pretty_name.sql`:

```jinja
{% macro pretty_name(column_name) %}
    {{ log("pretty_name called with " ~ column_name, info=True) }}
    {{ return(adapter.dispatch('pretty_name')(column_name)) }}
{% endmacro %}
```

```bash
dbt compile --select dim_customers
```

Watch the dbt output. You'll see your log messages. Remove the log line when you're done — they're noisy in real runs.

## Break it on purpose

1. Misspell the macro name in the model (`{{ prety_name('x') }}`). Run. Observe the parse-time error.
2. Call `pretty_name` with no argument (`{{ pretty_name() }}`). Observe the Jinja error.
3. Override `generate_schema_name` and accidentally make it return a schema with a space in the name (`{{ default_schema }} prod`). Run. Observe Postgres yelling.
4. Define two macros with the same name in different `.sql` files in `macros/`. Run. Which one wins? (Answer: dbt errors at parse time.)

## Checkpoint

1. What's the difference between calling a macro with `{{ my_macro(x) }}` and `{% set y = my_macro(x) %}`?
2. Why does `adapter.dispatch` need both a `default__` and adapter-specific implementations?
3. After overriding `generate_schema_name`, where does dbt look first — your macro or the built-in one?
4. If you wanted a macro that runs *before* every model, what dbt config would you use instead?

→ Next: [lab-03-snapshot-the-source.md](lab-03-snapshot-the-source.md)
