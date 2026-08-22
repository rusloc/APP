{{ config(
    materialized='table',
    post_hook=["{{ add_pk(this, 'customer_key') }}"]
) }}

with customers as (

    select * from {{ ref('stg_example_source__customer') }}

),

unknown_member as (

    select
        {{ unknown_key() }}                  as customer_key,
        cast(-1 as bigint)                   as customer_id,
        cast('Unknown' as varchar(100))      as customer_name,
        cast('unknown' as varchar(50))       as customer_segment,
        cast(null as date)                   as customer_since_date

),

dimension as (

    select
        {{ surrogate_key(['customer_id']) }} as customer_key,
        customer_id,
        customer_name,
        customer_segment,
        customer_since_date
    from customers

),

final as (

    select *, {{ audit_columns() }} from unknown_member
    union all
    select *, {{ audit_columns() }} from dimension

)

select * from final
