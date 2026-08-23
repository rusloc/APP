{{
    config(
        enabled=false,
        materialized='table_clone',
        clone_from='pub.fct_orders',
        schema='backup',
        tags=['utility']
    )
}}

-- Scenario A13 — zero-copy safety clone taken before a destructive rebuild.
--
-- DISABLED BY DEFAULT, and that is the design. A safety copy is a deliberate
-- act taken immediately before a risky operation. Left enabled, it would run on
-- every scheduled Fabric dbt Job, quietly re-cloning a fact table nobody is
-- about to refresh and paying storage for every clone that has since diverged.
--
-- Two deviations from the workbook, both forced:
--   1. clone_from is `pub.fct_orders`, not `marts.fct_orders`. This project
--      publishes the whole shop domain to ONE schema, `pub` - layer separation
--      is by model prefix, not by schema. A stale `marts.` here resolves to a
--      relation that does not exist.
--   2. It lives in models/shop/marts/, not models/utilities/. Guide v2 is
--      domain-first and has no models/utilities/ folder; that path was one of
--      the seven skill-vs-guide conflicts recorded in ADR-002.
--
-- ⚠ `table_clone` is a dbt-fabric-specific materialization and has not been
-- exercised here. If it is unavailable in dbt-fabric 1.10.0, this model errors
-- with an unknown-materialization message the moment it is enabled.
--
-- The drill:
--   1. set enabled=true
--   2. dbt run -s bak_fct_orders
--   3. dbt run -s fct_orders --full-refresh
--   4. verify: select count(*) from both - they should match, because the
--      refresh reads the same source
--   5. set enabled=false and DROP the clone. Clones are free only while they
--      share pages with the original; once either diverges you pay for both.
--
-- Restore path, if step 3 goes wrong (try it deliberately by adding `where 1=0`
-- to fct_orders first):
--   drop table pub.fct_orders;
--   create table pub.fct_orders as clone of backup.bak_fct_orders;
--
-- The select below is a placeholder. table_clone ignores it entirely - the
-- relation is created from clone_from - but dbt still requires a model file to
-- contain a query.

select 1 placeholder
