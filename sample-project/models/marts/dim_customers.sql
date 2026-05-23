with customers as (
    select * from {{ ref('stg_customers') }}
),

orders as (
    select * from {{ ref('stg_orders') }}
),

customer_orders as (
    select
        customer_id,
        min(ordered_at)                                                as first_order_at,
        max(ordered_at)                                                as most_recent_order_at,
        count(*)                                                       as lifetime_orders,
        sum(case when status = 'completed' then total_dollars else 0 end) as lifetime_revenue_dollars
    from orders
    group by 1
),

countries as (
    select * from {{ ref('country_codes') }}
)

select
    c.customer_id,
    c.customer_name,
    c.email,
    c.country_code,
    countries.country_name,
    c.signed_up_at,
    coalesce(co.lifetime_orders, 0)            as lifetime_orders,
    coalesce(co.lifetime_revenue_dollars, 0)   as lifetime_revenue_dollars,
    co.first_order_at,
    co.most_recent_order_at
from customers c
left join customer_orders co using (customer_id)
left join countries        using (country_code)
