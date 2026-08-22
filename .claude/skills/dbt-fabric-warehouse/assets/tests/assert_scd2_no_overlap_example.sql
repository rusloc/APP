-- Singular test template: fails if any customer has overlapping validity ranges in an SCD2 dim.
-- Rename / repoint to a real type-2 dimension; delete if unused.
{{ config(enabled=false) }}

with ranges as (

    select
        customer_id,
        valid_from_at,
        valid_to_at,
        lead(valid_from_at) over (partition by customer_id order by valid_from_at) as next_valid_from_at
    from {{ ref('dim_customer_history') }}

)

select *
from ranges
where next_valid_from_at is not null
  and valid_to_at > next_valid_from_at
