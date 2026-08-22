with source as (

    select * from {{ source('example_source', 'customer') }}

),

renamed as (

    select
        cast(CustomerID as bigint)                        as customer_id,
        cast(trim(CustomerName) as varchar(100))          as customer_name,
        lower(trim(cast(Segment as varchar(50))))         as customer_segment,
        cast(CreatedOn as date)                           as customer_since_date,
        cast(ModifiedOn as datetime2(6))                  as modified_at,
        cast(_loaded_at as datetime2(6))                  as loaded_at
    from source

),

final as (

    select * from renamed

)

select * from final
