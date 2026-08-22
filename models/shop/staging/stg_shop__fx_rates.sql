{{ config(materialized='view') }}

with source as (

    select * from {{ source('shop', 'fx_rates') }}

)

,renamed as (

    select
         cast(rate_date as date)                           rate_date
        -- char(3) -> varchar(3): BIN2 makes char() padding significant
        ,upper(trim(cast(currency as varchar(3))))         currency
        ,cast(rate_to_eur as decimal(10,4))                rate_to_eur
    from source

)

,final as (

    select * from renamed

)

select * from final
