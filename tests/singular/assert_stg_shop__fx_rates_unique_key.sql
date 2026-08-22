-- Composite-key uniqueness for stg_shop__fx_rates on (rate_date, currency).
--
-- NOTE: this passes when the landing zone is TRUNCATED before loading batch 2.
-- If you APPEND batch 2 instead, the three restated February dates produce two
-- rows per key and this test fails - correctly. That failure is the signal that
-- you need the delete+insert strategy from scenario A6, not a broken test.
--
-- Passes when it returns zero rows.

with duplicates as (

    select
         rate_date
        ,currency
        ,count(*) as row_count
    from {{ ref('stg_shop__fx_rates') }}
    group by
         rate_date
        ,currency
    having count(*) > 1

)

select * from duplicates
