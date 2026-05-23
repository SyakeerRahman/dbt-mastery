-- Fails if any order has a non-positive total. Singular tests return the failing rows.
select
    order_id,
    total_dollars
from {{ ref('fct_orders') }}
where total_dollars <= 0
