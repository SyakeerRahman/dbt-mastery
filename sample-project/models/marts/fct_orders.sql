{{
    config(
        materialized='incremental',
        unique_key='order_id',
        on_schema_change='append_new_columns'
    )
}}

with orders as (
    select * from {{ ref('stg_orders') }}

    {% if is_incremental() %}
        where ordered_at > (select coalesce(max(ordered_at), '1900-01-01') from {{ this }})
    {% endif %}
),

customers as (
    select customer_id, country_code from {{ ref('stg_customers') }}
)

select
    o.order_id,
    o.customer_id,
    c.country_code,
    o.ordered_at,
    o.status,
    o.total_dollars,
    case when o.status = 'completed' then o.total_dollars else 0 end as recognized_revenue_dollars
from orders o
left join customers c using (customer_id)
