{{
    config(
        materialized='incremental',
        incremental_strategy='merge',
        unique_key='order_id',
        on_schema_change='append_new_columns'
    )
}}

-- Scenario A3 — incremental `merge` on a single key.
--
-- GRAIN: one row per order_id. Enforced by the `deduped` CTE below, not by hope.
--
-- The `deduped` CTE is load-bearing, not tidiness. Batch 2 re-sends order_id
-- 1157, and Fabric's MERGE refuses a source that matches the same target row
-- twice:
--     "The MERGE statement attempted to UPDATE or DELETE the same row more
--      than once"
-- Delete the CTE and batch 2 fails outright. This is why stg_shop__orders keeps
-- the duplicate at severity: warn - staging reports it, the fact resolves it.
--
-- The incremental filter is on `updated_at`, NOT `created_at`. Order 999 was
-- created in January and updated in batch 2; filtering on created_at would
-- silently drop it. Late-arriving rows are the normal case, not the exception.
--
-- No `full_refresh=false` guard here on purpose - see fct_events.sql for A15
-- and the conflict with A13.

with orders as (

    select * from {{ ref('stg_shop__orders') }}

    {% if is_incremental() %}
    -- Look back N days from the newest row already loaded, rather than taking
    -- max(updated_at) exactly. A source system that back-dates an update by a
    -- few hours would otherwise be missed forever.
    where updated_at >= (
        select dateadd(day, -{{ var('lookback_days', 3) }}, max(updated_at))
        from {{ this }}
    )
    {% endif %}

)

,deduped as (

    select
         order_id
        ,customer_id
        ,order_status
        ,currency
        ,created_at
        ,updated_at
        ,is_deleted
        ,row_number() over (partition by order_id order by updated_at desc) rn
    from orders

)

,final as (

    select
         order_id
        ,customer_id
        ,order_status
        ,currency
        ,created_at
        ,updated_at
        ,is_deleted
    from deduped
    where rn = 1

)

select * from final
