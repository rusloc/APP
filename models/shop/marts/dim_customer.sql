{{
    config(
        materialized='table',
        post_hook=[
            "alter table {{ this }} add constraint pk_dim_customer primary key nonclustered (customer_key) not enforced",
            "update statistics {{ this }}"
        ]
    )
}}

-- Scenario A11 — a type-2 dimension built from the snapshot.
--
-- GRAIN: one row per (customer_id, valid_from) - i.e. one row per VERSION of a
-- customer, not one row per customer. Stating that precisely matters: joining
-- this to a fact without a validity predicate multiplies rows.
--
-- The surrogate key is hashed from (customer_id, dbt_valid_from) because
-- customer_id alone is no longer unique here. This is the join key facts should
-- carry; customer_id stays as the natural key for humans and for as-of joins.
--
-- valid_to is coalesced to 9999-12-31 rather than left null. Null means
-- "unknown" to SQL, and `order_date < null` is never true - an as-of join
-- against an open version would silently return nothing. A sentinel far-future
-- date makes the between-predicate work without special-casing.
--
-- Reads the SNAPSHOT, never stg_shop__customers directly. The staging view has
-- only the current state; all history lives in snap_shop__customers, and it is
-- gone forever if `dbt snapshot` has not been run. Snapshot before build, in
-- every schedule.

with snap as (

    select * from {{ ref('snap_shop__customers') }}

)

,final as (

    select
         {{ surrogate_key(['customer_id', 'dbt_valid_from']) }}    customer_key
        ,customer_id
        ,customer_name
        ,email
        ,country_code
        ,segment
        ,credit_limit
        ,is_active
        ,cast(dbt_valid_from as datetime2(6))                      valid_from
        ,coalesce(
             cast(dbt_valid_to as datetime2(6))
            ,cast('9999-12-31' as datetime2(6))
         )                                                         valid_to
        ,cast(case when dbt_valid_to is null then 1 else 0 end as bit)  is_current
    from snap

)

select * from final

-- ── The exercise this dimension exists for ───────────────────────────────────
--
-- Join fct_orders to this dim two ways and explain why revenue-by-segment
-- differs for customer 3, whose segment changed in batch 2:
--
--   as-of order time:  o.created_at >= d.valid_from and o.created_at < d.valid_to
--   current only:      d.is_current = 1
--
-- The first attributes each order to the segment the customer was in when they
-- ordered. The second restates all history under today's segment. Neither is
-- wrong; picking one silently is.
