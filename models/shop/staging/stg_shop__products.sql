{{ config(materialized='view') }}

with source as (

    select * from {{ source('shop', 'products') }}

)

,renamed as (

    select
         cast(product_id as bigint)                        product_id
        ,cast(product_name as varchar(100))                product_name
        ,lower(trim(cast(category as varchar(20))))        category
        ,cast(unit_price as decimal(12,2))                 unit_price
        ,cast(is_discontinued as bit)                      is_discontinued
        ,cast(modified_at as datetime2(6))                 modified_at
    from source

)

,final as (

    select * from renamed

)

select * from final
