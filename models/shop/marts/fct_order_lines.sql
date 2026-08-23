{{
    config(
        materialized='incremental',
        incremental_strategy='merge',
        unique_key=['order_id', 'line_no'],
        merge_update_columns=['quantity', 'discount_pct', 'updated_at']
    )
}}

-- Scenario A4 — `merge` on a COMPOSITE key with restricted update columns.
--
-- GRAIN: one row per (order_id, line_no).
--
-- `merge_update_columns` is the point of this scenario. Only quantity,
-- discount_pct and updated_at may ever be overwritten. `unit_price` is the
-- price AT ORDER TIME - it is deliberately allowed to diverge from the
-- product's current price, and a merge that refreshed it would silently
-- rewrite history on every past order the moment a price changed.
--
-- Variant to try: swap for merge_exclude_columns=['unit_price'] and confirm
-- identical behaviour. The two are inverses; the exclude form is safer on a
-- wide table, because a newly added column defaults to "updatable" rather than
-- being silently frozen.
--
-- Composite unique_key takes a LIST. A string 'order_id, line_no' is not the
-- same thing and produces a merge predicate on a column that does not exist.

with order_lines as (

    select * from {{ ref('stg_shop__order_lines') }}

    {% if is_incremental() %}
    where updated_at >= (
        select dateadd(day, -{{ var('lookback_days', 3) }}, max(updated_at))
        from {{ this }}
    )
    {% endif %}

)

,deduped as (

    -- Same MERGE-strictness protection as fct_orders. The order_lines extract
    -- has no known duplicate today, but a composite key is exactly where one
    -- appears first, and the failure mode is a hard MERGE error mid-run.
    select
         order_id
        ,line_no
        ,product_id
        ,quantity
        ,unit_price
        ,discount_pct
        ,updated_at
        ,row_number() over (partition by order_id, line_no order by updated_at desc) rn
    from order_lines

)

,final as (

    select
         order_id
        ,line_no
        ,product_id
        ,quantity
        ,unit_price
        ,discount_pct
        ,updated_at
    from deduped
    where rn = 1

)

select * from final
