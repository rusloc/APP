/* =============================================================================
   Init raw landing tables -- dbt-on-Fabric scenario kit
   =============================================================================
   Source      : dbt_scenarios.zip (batch_1/ and batch_2/ CSV extracts)
   Target      : a Fabric WAREHOUSE item (the workbook calls it `wh_scenarios`)
   Schema      : raw
   Run as      : connect to the target warehouse, then execute this whole script

   Safe to re-run: every CREATE is guarded. Nothing here drops data unless you
   deliberately uncomment section 1.

   NOT a Fabric item definition. This is a migration aid (guide section 29) and lives in
   sql/migrations/ because no `.Warehouse` database project exists in this repo
   yet. Once a Warehouse item is bootstrapped in Fabric and synced to
   fabric/workspaces/<key>/<name>.Warehouse/, canonical DDL for permanent objects
   moves there and this file is retired (guide section 15, section 51).

   Fabric Warehouse dialect notes applied below:
     - varchar / char / datetime2(6) / bit / decimal / date only.
       No nvarchar, no datetime, no money, no text.
     - No IDENTITY, no indexes, no DEFAULT constraints, no CHECK constraints.
     - CREATE SCHEMA must be alone in its batch -> wrapped in EXEC().
     - Collation is Latin1_General_100_BIN2_UTF8: case-sensitive AND
       trailing-space-sensitive. See the note on `currency` below.
============================================================================= */


/* -----------------------------------------------------------------------------
   0. Schema
----------------------------------------------------------------------------- */
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'raw')
    EXEC ('CREATE SCHEMA raw');
GO


/* -----------------------------------------------------------------------------
   1. RESET -- destructive. Commented out on purpose.
      Uncomment only to rebuild the landing zone from scratch.
----------------------------------------------------------------------------- */
-- DROP TABLE IF EXISTS raw.order_lines;
-- DROP TABLE IF EXISTS raw.orders;
-- DROP TABLE IF EXISTS raw.events;
-- DROP TABLE IF EXISTS raw.fx_rates;
-- DROP TABLE IF EXISTS raw.customers;
-- DROP TABLE IF EXISTS raw.products;
-- GO


/* -----------------------------------------------------------------------------
   2. Tables

   Column order matches the CSV headers exactly so COPY INTO works positionally.
   Do not add audit columns (_loaded_at etc.) unless you also add an explicit
   column list to every COPY INTO -- Fabric has no DEFAULT constraints to fill them.

   Nullability: key columns are NOT NULL so a malformed load fails loudly.
   Attributes are nullable -- a landing zone should accept what the source sent
   and let the dbt staging layer decide what is acceptable.
----------------------------------------------------------------------------- */

-- customers -- full extract, mutable (40 rows/batch)
-- `country_code` deliberately contains lowercase values (5 of 40 in batch 1).
-- Do NOT clean it here; upper(trim()) belongs in stg_shop__customers.
IF OBJECT_ID(N'raw.customers', N'U') IS NULL
CREATE TABLE raw.customers
(
     customer_id        bigint          NOT NULL
    ,customer_name      varchar(100)        NULL
    ,email              varchar(200)        NULL
    ,country_code       varchar(2)          NULL
    ,segment            varchar(20)         NULL
    ,credit_limit       decimal(12,2)       NULL
    ,is_active          bit                 NULL
    ,modified_at        datetime2(6)        NULL
);
GO

-- products -- full extract, mutable (15 rows/batch)
IF OBJECT_ID(N'raw.products', N'U') IS NULL
CREATE TABLE raw.products
(
     product_id         bigint          NOT NULL
    ,product_name       varchar(100)        NULL
    ,category           varchar(20)         NULL
    ,unit_price         decimal(12,2)       NULL
    ,is_discontinued    bit                 NULL
    ,modified_at        datetime2(6)        NULL
);
GO

-- orders -- incremental extract (152 rows batch 1, 47 batch 2)
-- `updated_at` is the incremental watermark.
-- WARNING: batch 2 contains an exact duplicate row (order_id = 1157). That is
-- deliberate curriculum -- it is what makes MERGE raise "attempted to update the
-- same row twice". Dedupe in the model with row_number(), never by adding a
-- constraint here.
IF OBJECT_ID(N'raw.orders', N'U') IS NULL
CREATE TABLE raw.orders
(
     order_id           bigint          NOT NULL
    ,customer_id        bigint              NULL
    ,order_status       varchar(20)         NULL
    ,currency           char(3)             NULL
    ,created_at         datetime2(6)        NULL
    ,updated_at         datetime2(6)        NULL
    ,is_deleted         bit                 NULL
);
GO

-- order_lines -- incremental extract (385 rows batch 1, 112 batch 2)
-- Composite grain: order_id + line_no. `unit_price` is the price at order time,
-- which is NOT products.unit_price -- that divergence is a modelling decision.
IF OBJECT_ID(N'raw.order_lines', N'U') IS NULL
CREATE TABLE raw.order_lines
(
     order_id           bigint          NOT NULL
    ,line_no            int             NOT NULL
    ,product_id         bigint              NULL
    ,quantity           int                 NULL
    ,unit_price         decimal(12,2)       NULL
    ,discount_pct       int                 NULL
    ,updated_at         datetime2(6)        NULL
);
GO

-- events -- append-only stream (364 rows batch 1, 61 batch 2)
-- `event_at` is the event_time for microbatch scenarios.
-- WARNING: 20 of the 61 batch-2 rows re-use batch-1 event_ids. Deliberate -- it
-- is the append-vs-dedupe lesson. Do not constrain event_id here.
IF OBJECT_ID(N'raw.events', N'U') IS NULL
CREATE TABLE raw.events
(
     event_id           bigint          NOT NULL
    ,customer_id        bigint              NULL
    ,event_type         varchar(20)         NULL
    ,event_at           datetime2(6)        NULL
    ,session_id         varchar(10)         NULL
    ,page               varchar(50)         NULL
);
GO

-- fx_rates -- daily rates, restated (84 rows batch 1, 12 batch 2)
-- Composite grain: rate_date + currency. Batch 2 restates 2026-02-26..28 with
-- different values for the same keys, then adds 2026-03-01.
IF OBJECT_ID(N'raw.fx_rates', N'U') IS NULL
CREATE TABLE raw.fx_rates
(
     rate_date          date            NOT NULL
    ,currency           char(3)         NOT NULL
    ,rate_to_eur        decimal(10,4)       NULL
);
GO


/* =============================================================================
   3. Why there are NO constraints above
   =============================================================================
   Fabric supports PRIMARY KEY / UNIQUE / FOREIGN KEY only as NOT ENFORCED
   metadata. NOT ENFORCED does not mean "harmless": the query optimizer TRUSTS
   these constraints and can simplify joins and aggregations on the strength of
   them. A NOT ENFORCED constraint that the data violates can produce silently
   WRONG query results -- worse than no constraint at all.

   Two of these tables violate their natural key BY DESIGN:

     raw.orders   -- order_id 1157 appears twice in batch 2 (verified)
     raw.events   -- 20 batch-2 event_ids also exist in batch 1 (verified)

   So no PK is declared on the landing zone. That is correct, not lazy.

   NOT ENFORCED keys belong on the MODELLED dim/fact tables, added in a post_hook
   AFTER dbt tests have proven uniqueness -- see scenarios.md section A2. Order matters:
   prove it, then declare it. Power BI relationship auto-detect needs those
   declarations; the raw layer does not.
============================================================================= */


/* =============================================================================
   4. Loading

   Option A -- dbt seeds. Copy the CSVs into seeds/ and let dbt create the tables.
   If you take this path you do NOT need this script at all; delete the tables it
   made, or dbt and this DDL become two owners of one object (guide section 51).
   Set +column_types in dbt_project.yml or everything lands as varchar.

   Option B -- COPY INTO from OneLake/ADLS (closer to production; makes source()
   and freshness meaningful). Load batch 1 first, run the models, then batch 2.

     COPY INTO raw.customers
     FROM 'https://<onelake-or-adls-path>/batch_1/customers.csv'
     WITH (FILE_TYPE = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a');

   Repeat per table. Row counts to expect:

     table          batch_1   batch_2
     customers           40        40    full extract  -> TRUNCATE before loading
     products            15        15    full extract  -> TRUNCATE before loading
     orders             152        47    delta         -> truncate OR append
     order_lines        385       112    delta         -> truncate OR append
     events             364        61    delta         -> truncate OR append
     fx_rates            84        12    delta         -> truncate OR append

   Truncate-then-load simulates a landing zone holding only the latest delta.
   Appending simulates an ever-growing landing table. scenarios.md states which
   one each scenario assumes -- they are not interchangeable.

     TRUNCATE TABLE raw.customers;
     TRUNCATE TABLE raw.products;
     -- TRUNCATE TABLE raw.orders;        -- only if the scenario says truncate
     -- TRUNCATE TABLE raw.order_lines;
     -- TRUNCATE TABLE raw.events;
     -- TRUNCATE TABLE raw.fx_rates;

   NOTE on `currency char(3)`: this follows the kit's data dictionary. Under
   BIN2 collation, char() padding is significant -- a 2-character currency would
   be stored as 'US ' and would not equal 'US'. Every value in this dataset is
   exactly 3 characters so it is safe here. In a real warehouse prefer
   varchar(3) and avoid the class of bug entirely.

   The two seed tables (country_codes, order_status) get NO DDL here -- they are
   dbt seeds and dbt creates them. Adding CREATE TABLE for them would put two
   owners on one object.
============================================================================= */


/* -----------------------------------------------------------------------------
   5. Verify
----------------------------------------------------------------------------- */
SELECT  s.name AS [schema]
       ,t.name AS [table]
       ,(SELECT COUNT(*) FROM sys.columns c WHERE c.object_id = t.object_id) AS columns
FROM    sys.tables  AS t
JOIN    sys.schemas AS s ON s.schema_id = t.schema_id
WHERE   s.name = 'raw'
ORDER BY t.name;
GO
