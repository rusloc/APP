-- Composite-key uniqueness for stg_shop__order_lines.
--
-- dbt's built-in `unique` test is single-column, and dbt_utils (which supplies
-- unique_combination_of_columns) is not supported on Fabric. A singular test is
-- the dependency-free way to assert a composite grain.
--
-- Passes when it returns zero rows.

with duplicates as (

    select
         order_id
        ,line_no
        ,count(*) as row_count
    from {{ ref('stg_shop__order_lines') }}
    group by
         order_id
        ,line_no
    having count(*) > 1

)

select * from duplicates
