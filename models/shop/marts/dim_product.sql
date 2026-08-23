{{
    config(
        materialized='table',
        post_hook=[
            "alter table {{ this }} add constraint pk_dim_product primary key nonclustered (product_key) not enforced",
            "update statistics {{ this }}"
        ]
    )
}}

-- Scenario A2 — `table` materialization, rebuilt in full every run.
--
-- GRAIN: one row per product_id. Type-1: attributes are overwritten, no history.
--
-- Why the post-hook exists at all: `table` on Fabric is CTAS-new -> drop-old ->
-- rename. The constraint lives on the OLD table and dies with it, so it has to
-- be re-applied after every single run. Same for statistics.
--
-- NOT ENFORCED is the only kind of key Fabric has, and the optimizer TRUSTS it.
-- Declaring it here is safe only because `unique`/`not_null` tests on
-- product_key run against this model - prove uniqueness first, then declare it.
-- That ordering is the whole reason the raw landing tables carry no keys at all.

with products as (

    select * from {{ ref('stg_shop__products') }}

)

,final as (

    select
         {{ surrogate_key(['product_id']) }}               product_key
        ,product_id
        ,product_name
        ,category
        ,unit_price
        ,is_discontinued
        ,modified_at
    from products

)

select * from final
