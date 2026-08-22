{{ config(materialized='view') }}

-- 1:1 with the source. No deduplication here: batch 2 contains a deliberate
-- duplicate of order_id 1157, and staging's job is to type and normalise, not to
-- decide which row wins. That decision belongs to fct_orders (scenario A3),
-- where row_number() picks the latest by updated_at.

with source as (

    select * from {{ source('shop', 'orders') }}

)

,renamed as (

    select
         cast(order_id as bigint)                          order_id
        ,cast(customer_id as bigint)                       customer_id
        ,lower(trim(cast(order_status as varchar(20))))    order_status
        -- cast char(3) -> varchar(3) first: under BIN2 collation the blank
        -- padding of char() is significant, so 'US ' would not equal 'US'.
        ,upper(trim(cast(currency as varchar(3))))         currency
        ,cast(created_at as datetime2(6))                  created_at
        ,cast(updated_at as datetime2(6))                  updated_at
        ,cast(is_deleted as bit)                           is_deleted
    from source

)

,final as (

    select * from renamed

)

select * from final
