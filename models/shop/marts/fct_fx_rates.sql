{{
    config(
        materialized='incremental',
        incremental_strategy='delete+insert',
        unique_key='rate_date'
    )
}}

-- Scenario A6 — `delete+insert` for restated partitions.
--
-- GRAIN: one row per (rate_date, currency).
--
-- Note the mismatch, because it is intentional: the GRAIN is
-- (rate_date, currency) but `unique_key` is rate_date ALONE. Here unique_key is
-- not a row identifier - it is the PARTITION to replace. dbt deletes every
-- target row whose rate_date appears in the incoming set, then inserts the
-- incoming rows whole. That is precisely the semantics a restatement needs:
-- batch 2 restates 2026-02-26..28, so all currencies for those three days are
-- swapped out together, not merged row by row.
--
-- A `merge` on (rate_date, currency) would also work, but it cannot express
-- "this day's rates were withdrawn" - a currency dropped from a restated day
-- would linger in the target forever. delete+insert removes it.
--
-- TRAP: delete+insert is TWO statements and is NOT atomic. A reader between the
-- two sees the day missing entirely. Do NOT try to wrap it in
-- pre_hook='begin tran' / post_hook='commit' - the adapter manages its own
-- transactions and hand-rolled ones deadlock or leak. Schedule off-peak, or
-- accept merge's different semantics.

with fx_rates as (

    select * from {{ ref('stg_shop__fx_rates') }}

    {% if is_incremental() %}
    -- Restatements arrive with OLD rate_dates, so no upper-bound filter and no
    -- max(rate_date) watermark. Anything the source hands us in this window is
    -- authoritative for its day. Widen lookback_days if restatements reach
    -- further back than 3 days.
    where rate_date >= (
        select dateadd(day, -{{ var('lookback_days', 3) }}, max(rate_date))
        from {{ this }}
    )
    {% endif %}

)

,final as (

    select
         rate_date
        ,currency
        ,rate_to_eur
    from fx_rates

)

select * from final
