-- The A1 acceptance test.
--
-- raw.customers.country_code holds mixed case on purpose (5 of 40 rows are
-- lowercase in batch 1). If staging forgets upper(trim()), this returns rows and
-- the build fails here - rather than silently dropping every lowercase customer
-- from a downstream join to country_codes.iso2 under BIN2 collation.
--
-- The comparison itself must be binary to mean anything: under a case-INsensitive
-- collation `country_code <> upper(country_code)` is always false and this test
-- would pass vacuously. Fabric's Latin1_General_100_BIN2_UTF8 is binary, so the
-- plain comparison is genuinely case-sensitive here.
--
-- Passes when it returns zero rows.

with not_normalised as (

    select
         customer_id
        ,country_code
    from {{ ref('stg_shop__customers') }}
    where country_code <> upper(country_code)
       or country_code <> trim(country_code)

)

select * from not_normalised
