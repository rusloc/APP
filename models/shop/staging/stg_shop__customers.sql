{{ config(materialized='view') }}

with source as (

    select * from {{ source('shop', 'customers') }}

)

,renamed as (

    select
         cast(customer_id as bigint)                       customer_id
        ,cast(customer_name as varchar(100))               customer_name
        ,lower(trim(cast(email as varchar(200))))          email
        ,upper(trim(cast(country_code as varchar(2))))     country_code
        ,lower(trim(cast(segment as varchar(20))))         segment
        ,cast(credit_limit as decimal(12,2))               credit_limit
        ,cast(is_active as bit)                            is_active
        ,cast(modified_at as datetime2(6))                 modified_at
    from source

)

,final as (

    select * from renamed

)

select * from final
