with source as (
    select * from {{ source('raw', 'customers') }}
),

renamed as (
    select
        customer_id,
        full_name        as customer_name,
        lower(email)     as email,
        country_code,
        signed_up_at,
        updated_at
    from source
)

select * from renamed
