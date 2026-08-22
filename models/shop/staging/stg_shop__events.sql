{{ config(materialized='view') }}

-- Append-only stream. 20 batch-2 rows re-send batch-1 event_ids; staging keeps
-- them. Deduplication is the append-vs-dedupe lesson in scenario A5.

with source as (

    select * from {{ source('shop', 'events') }}

)

,renamed as (

    select
         cast(event_id as bigint)                          event_id
        ,cast(customer_id as bigint)                       customer_id
        ,lower(trim(cast(event_type as varchar(20))))      event_type
        ,cast(event_at as datetime2(6))                    event_at
        ,cast(session_id as varchar(10))                   session_id
        ,cast(page as varchar(50))                         page
    from source

)

,final as (

    select * from renamed

)

select * from final
