{{
    config(
        materialized='incremental',
        incremental_strategy='append',
        full_refresh=false
    )
}}

-- Scenario A5 — `append`, the cheapest possible incremental load.
-- Scenario A15 — `full_refresh=false` guard (see the note at the bottom).
--
-- GRAIN: one row per row received. NOT one row per event_id, and that is the
-- entire lesson.
--
-- APPEND NEVER DEDUPES. There is no unique_key, no merge, no matching - dbt
-- inserts whatever the select returns. Batch 2 re-sends 20 event_ids that
-- already exist, so the target ends up with 20 genuine duplicates:
--     select count(*) - count(distinct event_id) from {{ this }}   -->  20
--
-- Three ways out, in increasing cost:
--   (a) switch to incremental_strategy='merge' with unique_key='event_id'
--   (b) dedupe in a downstream view, keeping the raw append cheap
--   (c) make the landing zone idempotent so duplicates never arrive
-- Compare (a) against this model using queryinsights.exec_requests_history and
-- total_elapsed_time_ms before deciding - merge is not free.
--
-- ASSUMPTION worth stating: the lookback filter below assumes raw.events is
-- TRUNCATE-AND-LOAD per batch, which is how the workbook stages it. If the
-- landing table instead accumulates every batch, this filter re-appends the
-- whole lookback window on each run and the duplicate count grows beyond 20.

with events as (

    select * from {{ ref('stg_shop__events') }}

    {% if is_incremental() %}
    where event_at >= (
        select dateadd(day, -{{ var('lookback_days', 3) }}, max(event_at))
        from {{ this }}
    )
    {% endif %}

)

,final as (

    select
         event_id
        ,event_type
        ,event_at
    from events

)

select * from final

-- ── A15: why the guard sits on THIS model ────────────────────────────────────
--
-- The workbook puts `full_refresh=false` on fct_orders. It cannot go there:
-- A13 requires `dbt run -s fct_orders --full-refresh` to actually run, and the
-- guard makes dbt silently skip it. The two scenarios contradict each other.
--
-- This model is the better home for it on real grounds. Under truncate-and-load
-- staging, a full refresh of fct_events rebuilds from ONLY the batch currently
-- sitting in raw - every earlier event is destroyed, and no re-run brings them
-- back. That is exactly the accident the guard exists to prevent.
--
-- Cost of the placement: A5's "measure append vs merge" exercise needs a
-- rebuild, so the guard has to be commented out for the duration of that
-- comparison. Deliberate, and cheaper than losing history.
--
-- Behaviour: `dbt run --full-refresh` logs a skip for this model and leaves it
-- untouched. To genuinely rebuild it, drop the relation by hand first.
