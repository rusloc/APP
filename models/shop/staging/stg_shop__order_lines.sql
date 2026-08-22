{{ config(materialized='view') }}

with source as (

    select * from {{ source('shop', 'order_lines') }}

)

,renamed as (

    select
         cast(order_id as bigint)                          order_id
        ,cast(line_no as int)                              line_no
        ,cast(product_id as bigint)                        product_id
        ,cast(quantity as int)                             quantity
        -- price at order time; NOT products.unit_price
        ,cast(unit_price as decimal(12,2))                 unit_price
        ,cast(discount_pct as int)                         discount_pct
        ,cast(updated_at as datetime2(6))                  updated_at
    from source

)

,final as (

    select * from renamed

)

select * from final
