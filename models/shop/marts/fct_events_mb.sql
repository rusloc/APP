{{
    config(
        materialized='incremental',
        incremental_strategy='microbatch',
        event_time='event_at',
        batch_size='day',
        begin='2026-02-22',
        unique_key='event_id'
    )
}}

-- Scenario A7 — `microbatch`: one independent batch per day, retryable.
--
-- GRAIN: one row per event_id (because unique_key is set - see the trap below).
--
-- ⚠ THE MOST LIKELY MODEL IN THIS PROJECT TO FAIL ON FIRST RUN. Microbatch is a
-- dbt 1.9+ strategy and each adapter implements it separately. Whether
-- dbt-fabric 1.10.0 supports it has NOT been verified here - the workbook says
-- to check the adapter release notes before relying on it, and that check has
-- not been done. If the Fabric dbt Job errors on an unknown incremental
-- strategy, this model is the cause. It is tagged so it can be excluded without
-- touching the rest of Part A.
--
-- No is_incremental() block and no manual date filter: that is correct, not an
-- omission. dbt injects the batch window itself, which is why `event_time` must
-- also be declared on the upstream stg_shop__events (done in _shop__models.yml)
-- so the filter can be pushed up to the source rather than scanning everything.
--
-- TRAP: without `unique_key`, microbatch appends per batch and the 20 re-sent
-- event_ids duplicate exactly as they do in fct_events (A5). With it, each
-- slice becomes a delete+insert or merge for that day only.
--
-- First run creates 8 daily batches, 2026-02-22 .. 2026-03-01. A later run
-- processes only the new day plus the lookback. Backfill one day on demand:
--
--   dbt run -s fct_events_mb --event-time-start "2026-02-25" --event-time-end "2026-02-26"
--
-- `begin` is the floor for the very first build. It is a hard-coded date on
-- purpose - it marks when this stream started, and it must never drift.

select
     event_id
    ,event_type
    ,event_at
from {{ ref('stg_shop__events') }}
