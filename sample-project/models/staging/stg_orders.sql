with source as (
    select * from {{ source('raw', 'orders') }}
),

renamed as (
    select
        order_id,
        customer_id,
        ordered_at,
        status,
        total_cents,
        {{ cents_to_dollars('total_cents') }} as total_dollars
    from source
)

select * from renamed
