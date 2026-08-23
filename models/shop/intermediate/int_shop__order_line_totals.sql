{{ config(materialized='view') }}

-- Scenario A14 — `ephemeral` proved unusable, then converted to a view.
--
-- GRAIN: one row per (order_id, line_no) - same as the source lines, with the
-- extended amount computed once so downstream models cannot each invent their
-- own discount arithmetic.
--
-- ── What A14 is actually about ───────────────────────────────────────────────
--
-- This model was written first as:
--
--     {{ config(materialized='ephemeral') }}
--
-- Ephemeral models are not built at all. dbt inlines them into every consumer
-- as a CTE. On Fabric that is a problem rather than an optimisation:
--
--   * Fabric Warehouse does not accept nested WITH clauses. An ephemeral model
--     that itself uses CTEs - which the house three-CTE pattern guarantees -
--     produces a WITH inside a WITH the moment anything refs it.
--   * The failure surfaces in the CONSUMER, not here. The error names a model
--     that looks fine, and the compiled SQL is the only place the real shape is
--     visible. Read target/compiled/, not the model file.
--   * Nothing exists in the warehouse to inspect, so there is no way to check
--     the intermediate result when a number comes out wrong.
--
-- A view costs effectively nothing here - Fabric resolves it at query time
-- exactly as it would an inlined CTE - and it is inspectable, testable and
-- refable. That is the whole trade, and it is why `ephemeral` is banned
-- project-wide in dbt_project.yml.
--
-- To reproduce the failure: flip the config above to 'ephemeral', add a model
-- that refs this one, and run it.

with order_lines as (

    select * from {{ ref('stg_shop__order_lines') }}

)

,final as (

    select
         order_id
        ,line_no
        ,product_id
        ,quantity
        ,unit_price
        ,discount_pct
        -- Rounded at the line, not at the sum: rounding an aggregate of
        -- unrounded lines drifts from the invoice by a cent per few hundred
        -- lines, and reconciliation against the source is how you find out.
        ,cast(
             round(quantity * unit_price * (1 - discount_pct / 100.0), 2)
             as decimal(14,2)
         )                                                  line_amount
        ,updated_at
    from order_lines

)

select * from final
