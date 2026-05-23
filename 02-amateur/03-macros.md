# 3. Macros

## The one-sentence answer

A macro is a reusable Jinja function defined in `macros/` and called like a normal function in your SQL.

## Defining and using one

`macros/cents_to_dollars.sql`:

```jinja
{% macro cents_to_dollars(column_name, precision=2) %}
    round(({{ column_name }} / 100.0)::numeric, {{ precision }})
{% endmacro %}
```

Used in a model:

```sql
select
    order_id,
    {{ cents_to_dollars('total_cents') }} as total_dollars
from {{ source('raw', 'orders') }}
```

Compiles to:

```sql
select
    order_id,
    round((total_cents / 100.0)::numeric, 2) as total_dollars
from raw.orders
```

That's it. A macro is a function that returns text.

## Why bother

- **DRY.** Without it, you write `round((... / 100.0)::numeric, 2)` in eight places. With it, one place.
- **Cross-warehouse compat.** Macros can dispatch on `target.type` and emit Postgres syntax for Postgres, Snowflake syntax for Snowflake.
- **Generated SQL.** Pivot a list of statuses into columns. Generate one model per region.

## Calling other macros

```jinja
{% macro net_revenue(amount_col, refund_col) %}
    coalesce({{ amount_col }}, 0) - coalesce({{ refund_col }}, 0)
{% endmacro %}
```

```sql
select customer_id, sum({{ net_revenue('gross_dollars', 'refund_dollars') }}) from ...
```

## Returning vs printing

The body of a macro is concatenated into the rendered output. To return a value programmatically:

```jinja
{% macro get_payment_methods() %}
    {{ return(['credit_card', 'bank_transfer', 'paypal']) }}
{% endmacro %}
```

Then:

```jinja
{% set methods = get_payment_methods() %}
{% for m in methods %}
    sum(case when method = '{{ m }}' then amount else 0 end) as {{ m }}_amount,
{% endfor %}
```

This pattern — a macro that returns a list, iterated by a calling macro — is how dbt_utils builds pivot helpers.

## dbt_utils — the macros you don't have to write

Already in this project's `packages.yml`. Examples:

```sql
{{ dbt_utils.generate_surrogate_key(['order_id', 'line_number']) }}

{{ dbt_utils.date_spine(
     datepart="day",
     start_date="cast('2024-01-01' as date)",
     end_date="current_date") }}

-- as a test:
- dbt_utils.expression_is_true:
    expression: "total_dollars >= 0"

- dbt_utils.unique_combination_of_columns:
    combination_of_columns: [customer_id, ordered_at]
```

Browse the docs at [hub.getdbt.com](https://hub.getdbt.com) — `dbt_utils`, `dbt_expectations`, `dbt_date` cover 90% of what you'd otherwise write.

## Built-in helpers worth knowing

```jinja
{{ adapter.dispatch('my_macro')(arg) }}    -- pick implementation by warehouse type
{{ dbt_utils.star(from=ref('stg_orders')) }}  -- expands * with exclusions
{{ log("debug message", info=True) }}      -- prints to stdout during run
```

`log()` is the equivalent of `print()` for dbt — use it when a model isn't compiling the way you expected.

## Overriding dbt's own macros

dbt's behavior is itself a bunch of macros. Override one by defining a macro with the same name in your project. Common one: `generate_schema_name`, which controls how dev/prod schemas are named. We do that in [Lab 2](hands-on/lab-02-write-a-macro.md).

## Common pitfalls

- Treating macros like Python functions and trying to do arithmetic on dbt objects. Macros emit *text*; the math happens in the warehouse, not in Jinja.
- Macros calling macros calling macros, four levels deep. Hard to debug. Inline back to one level.
- Forgetting that `{% macro %}` defines, doesn't call. Calling is `{{ macro_name(...) }}`.
- Returning a value with `return()` and using `{{ ... }}` to render the macro — you'll print the return value as text. Use `{% set x = macro() %}` instead.

## What's next

The materialization that uses macros heavily: incremental models.

→ [04-incremental-models.md](04-incremental-models.md)
