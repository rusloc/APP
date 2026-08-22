# dbt on Microsoft Fabric Warehouse — scenario workbook

A learning / testing kit for `dbt-fabric`. Feed this file plus the CSVs to an AI assistant (or a human) and
work through the scenarios one at a time. Every scenario states the **goal**, the **data it uses**, the **model
+ config**, the **expected outcome after batch 1 and batch 2**, a **validation query**, and the **Fabric trap** that
makes the scenario worth doing.

Conventions: dbt Core 1.9+, `dbt-fabric` adapter, project name `scenario_dwh`, target warehouse `wh_scenarios`,
profile schema `dbo`. Raw tables live in schema `raw` and are reloaded from `batch_1/` then `batch_2/` (see
*Loading the data*). Model SQL follows the dbt-fabric-warehouse house rules: flat CTE chain → `final` → `select
* from final`, lowercase keywords, leading commas, explicit casts in staging, no `order by` in non-final CTEs,
`varchar`/`datetime2(6)`/`bit` only.

---

## 0. The dataset

Synthetic B2C/B2B order system, two extracts one day apart. Small on purpose (everything runs in seconds) but
every row that differs between batches exists to exercise a specific dbt behaviour.

| Raw table | Batch 1 | Batch 2 | Nature | What changes in batch 2 |
|---|---|---|---|---|
| `raw.customers` | 40 | 40 | Full extract, mutable | 3 attribute changes (ids 3, 7, 12), id 15 deactivated, id 40 **hard-deleted** (missing), id 41 new |
| `raw.products` | 15 | 15 | Full extract, mutable | id 105 discontinued, id 110 price +10 % |
| `raw.orders` | 152 | 47 | **Incremental extract** (last 40 + changes) | 6 status progressions, 1 soft delete (`is_deleted=1`), 1 **late-arriving** order (`order_id=999`, created 15 Jan), 5 new orders on 1 Mar, **1 exact duplicate row** |
| `raw.order_lines` | 385 | 112 | Incremental extract, follows orders | 1 line quantity change (line-level update), lines for order 999 and new orders |
| `raw.events` | 367 | 66 | Append-only stream | 46 events for 1 Mar + **20 re-sent events** from batch 1 (overlap) |
| `raw.fx_rates` | 84 | 12 | Daily rates, restated | last 3 days of Feb **restated**, 1 Mar added |
| `seeds/country_codes` | 6 | — | Static | — |
| `seeds/order_status` | 6 | — | Static | — |

Deliberate data smells (do not "fix" the CSVs — they are the curriculum):
- `customers.country_code` has lowercase values for every 7th id (`de` vs `DE`) → BIN2 collation lessons.
- `orders` batch 2 contains one exact duplicate row → `MERGE` "attempted to update the same row twice".
- Events overlap between batches → append vs dedupe.
- `order_lines.unit_price` snapshots the product price at order time; `products.unit_price` changes → which price is "right" is a modelling decision.
- `orders.created_at` / `updated_at` are naive timestamps (assume UTC).

Column dictionary is in `README.md`.

### Loading the data

Option A — **seeds** (fastest for learning; all tables are small):
```
seeds/
  raw_customers.csv   ← copy batch_1/customers.csv, then overwrite with batch_2 for the second run
  ...
```
Configure types (otherwise everything lands as `varchar`):
```yaml
seeds:
  scenario_dwh:
    +schema: raw
    raw_orders:
      +column_types: {order_id: bigint, customer_id: bigint, order_status: 'varchar(20)', currency: 'char(3)',
                      created_at: 'datetime2(6)', updated_at: 'datetime2(6)', is_deleted: bit}
```
Option B — **COPY INTO** from ADLS/OneLake into `raw.*` tables (closer to production; lets `source()` + freshness
work properly). Put batch folders in a Lakehouse `Files/` area and run:
```sql
copy into [raw].[orders] from 'https://<onelake-or-adls-path>/batch_1/orders.csv'
with (file_type = 'csv', firstrow = 2, fieldterminator = ',', rowterminator = '0x0a');
```
Use `truncate table raw.orders` before loading batch 2 for full-extract tables; for the incremental-extract
tables (`orders`, `order_lines`, `events`, `fx_rates`) you may either truncate+load (simulating a landing zone
that holds only the latest delta) or append (simulating an ever-growing landing table). Scenarios state which.

The workflow for every scenario: load batch 1 → `dbt build -s <models>` → inspect → load batch 2 →
`dbt build -s <models>` → run the validation query → compare with *Expected*.

---

## Part A — Materializations & update strategies

### A1. `view` staging layer with explicit casting
**Goal.** Build `stg_shop__customers`, `stg_shop__orders`, `stg_shop__order_lines`, `stg_shop__products`,
`stg_shop__events`, `stg_shop__fx_rates` as views; every column cast, keys normalised.
**Data.** All raw tables.
**Model.**
```sql
-- models/staging/shop/stg_shop__customers.sql
{{ config(materialized='view') }}
with source as (
    select * from {{ source('shop', 'customers') }}
)
,renamed as (
    select
         cast(customer_id as bigint)                       customer_id
        ,cast(customer_name as varchar(100))               customer_name
        ,lower(trim(cast(email as varchar(200))))          email
        ,upper(trim(cast(country_code as varchar(2))))     country_code
        ,lower(trim(cast(segment as varchar(20))))         segment
        ,cast(credit_limit as decimal(12,2))               credit_limit
        ,cast(is_active as bit)                            is_active
        ,cast(modified_at as datetime2(6))                 modified_at
    from source
)
,final as (
    select * from renamed
)
select * from final
```
**Expected.** Batch 1: 40 rows, 6 distinct `country_code` values (all upper). Without `upper(trim())` you get 8+.
**Validate.** `select country_code, count(*) from dbo_staging.stg_shop__customers group by country_code`.
**Trap.** BIN2 collation: `'de' <> 'DE'`; a downstream join to `country_codes.iso2` silently drops every 7th customer.

### A2. `table` mart rebuilt every run (default)
**Goal.** `dim_product` as a plain table with a `NOT ENFORCED` PK added in a post-hook.
**Config.**
```sql
{{ config(
    materialized='table',
    post_hook=[
        "alter table {{ this }} add constraint pk_dim_product primary key nonclustered (product_key) not enforced",
        "update statistics {{ this }}"
    ]
) }}
```
**Expected.** Batch 2 rebuild picks up the price change and discontinued flag; PK constraint exists after each
run (it is dropped with the old table every time — hence the hook).
**Validate.** `select * from sys.key_constraints where parent_object_id = object_id('marts.dim_product')`.
**Trap.** `table` = CTAS new → drop old → rename; not atomic; constraints and grants vanish on every run.

### A3. `incremental` / `merge` with a single key (fact with updates)
**Goal.** `fct_orders` keyed on `order_id`, statuses update in place.
**Data.** `orders` (batch 2 loaded as delta), `order_status` seed.
**Model.**
```sql
{{ config(
    materialized='incremental',
    incremental_strategy='merge',
    unique_key='order_id',
    on_schema_change='append_new_columns'
) }}
with orders as (
    select * from {{ ref('stg_shop__orders') }}
    {% if is_incremental() %}
    where updated_at >= (select dateadd(day, -{{ var('lookback_days', 3) }}, max(updated_at)) from {{ this }})
    {% endif %}
)
,deduped as (
    select
         *
        ,row_number() over (partition by order_id order by updated_at desc) rn
    from orders
)
,final as (
    select
         order_id, customer_id, order_status, currency, created_at, updated_at, is_deleted
    from deduped
    where rn = 1
)
select * from final
```
**Expected.** Batch 1: 152 rows. Batch 2: 158 rows (152 + 999 + 5 new); 6 rows changed status; the duplicate
row is collapsed by the `deduped` CTE. Order 999 (created 15 Jan) **is** picked up because the filter is on
`updated_at`, not `created_at`.
**Validate.**
```sql
select count(*) rows_cnt, count(distinct order_id) keys_cnt, sum(case when order_status='delivered' then 1 end) delivered
from marts.fct_orders;
```
**Trap.** Remove the `deduped` CTE and rerun batch 2 → `MERGE` fails: *The MERGE statement attempted to UPDATE or
DELETE the same row more than once*. Fabric's MERGE is strict about source uniqueness.

### A4. `merge` with composite key + restricted update columns
**Goal.** `fct_order_lines` keyed on `(order_id, line_no)`; only `quantity`, `discount_pct`, `updated_at` may be
updated (price at order time is immutable).
**Config.**
```sql
{{ config(
    materialized='incremental',
    unique_key=['order_id', 'line_no'],
    merge_update_columns=['quantity', 'discount_pct', 'updated_at']
) }}
```
**Expected.** Batch 2: the one changed line shows `quantity = 9`; `unit_price` unchanged even though the
product's price rose 10 % (because `fct_order_lines` reads the line price, and merge won't touch it anyway).
**Validate.** `select * from marts.fct_order_lines where quantity = 9`.
**Variant.** Swap for `merge_exclude_columns=['unit_price']` and confirm identical behaviour.

### A5. `incremental` / `append` for immutable events
**Goal.** `fct_events` append-only, cheapest possible load.
**Config.** `materialized='incremental', incremental_strategy='append'` with an `event_at` lookback filter.
**Expected.** Batch 1: 367 rows. Batch 2 (landing table truncated+loaded with 66 rows): 433 rows — **20 are
duplicates** because the stream re-sent them.
**Validate.** `select count(*) - count(distinct event_id) dup_cnt from marts.fct_events` → 20.
**Lesson.** Append never dedupes. Either (a) switch to `merge` on `event_id` (more CU), (b) dedupe in a
downstream view, or (c) ensure the landing zone is idempotent. Try (a) and measure run time with
`queryinsights.exec_requests_history` — compare `total_elapsed_time_ms` of the two strategies.

### A6. `incremental` / `delete+insert` for restated partitions
**Goal.** `fct_fx_rates` reloading whole days when rates are restated.
**Config.**
```sql
{{ config(
    materialized='incremental',
    incremental_strategy='delete+insert',
    unique_key='rate_date'
) }}
```
**Expected.** Batch 2 (12 rows: 3 restated days + 1 Mar): dbt deletes every row whose `rate_date` is in the
incoming set, then inserts the 12 rows → 87 rows total, restated USD/GBP rates replaced.
**Validate.** `select rate_date, currency, rate_to_eur from marts.fct_fx_rates where rate_date >= '2026-02-26' order by 1,2`.
**Trap.** Two statements, not atomic — a reader between delete and insert sees a gap. Wrap critical cases in a
`pre_hook='begin tran'` / `post_hook='commit'`? **No** — the adapter manages transactions; schedule off-peak or use
`merge` instead. Also `unique_key` here is a *partition column*, not a row key — that is intended.

### A7. `incremental` / `microbatch` for time-sliced events
**Goal.** Process `fct_events_mb` per day with retries and backfill.
**Config.**
```sql
{{ config(
    materialized='incremental',
    incremental_strategy='microbatch',
    event_time='event_at',
    batch_size='day',
    begin='2026-02-22',
    unique_key='event_id'
) }}
select * from {{ ref('stg_shop__events') }}
```
Set `event_time: event_at` on the staging model too (or on the source) so dbt can filter upstream.
**Expected.** First run creates 8 batches (22 Feb–1 Mar). Batch 2 run processes only 1 Mar (+ lookback). Backfill
a single day: `dbt run -s fct_events_mb --event-time-start "2026-02-25" --event-time-end "2026-02-26"`.
**Validate.** `select cast(event_at as date) d, count(*) from marts.fct_events_mb group by cast(event_at as date)`.
**Trap.** Without `unique_key` microbatch behaves as append-per-batch → the 20 re-sent events duplicate. With it,
each batch is a `delete+insert`/`merge` per slice — check the adapter's current microbatch implementation in
`dbt-fabric` release notes before relying on it in prod.

### A8. `snapshot` with `timestamp` strategy (SCD2 customers)
**Goal.** `snap_shop__customers` tracking every attribute change.
**Config (YAML snapshot, dbt ≥ 1.9).**
```yaml
snapshots:
  - name: snap_shop__customers
    relation: ref('stg_shop__customers')
    config:
      schema: snapshots
      unique_key: customer_id
      strategy: timestamp
      updated_at: modified_at
```
**Expected.** After batch 1: 40 rows, all `dbt_valid_to is null`. After batch 2: 44 rows — ids 3, 7, 12, 15 each
get a closed row + a new open row; id 41 appears; id 40 stays open (not detected as deleted).
**Validate.**
```sql
select customer_id, count(*) versions from snapshots.snap_shop__customers group by customer_id having count(*) > 1;
```
**Trap.** Snapshot from the staging **view**, not the raw table, so constraints/unsupported types don't break it.
`dbt snapshot` must run before `dbt build` in any schedule.

### A9. `snapshot` with `hard_deletes: new_record`
**Goal.** Detect that customer 40 vanished in batch 2.
**Config.** Add `hard_deletes: new_record` to A8 (or `invalidate` for the older behaviour).
**Expected.** Batch 2: customer 40's row is closed and a new row with `dbt_is_deleted = 'True'` appears
(`new_record`), or just closed (`invalidate`).
**Validate.** `select * from snapshots.snap_shop__customers where customer_id = 40`.

### A10. `snapshot` with `check` strategy and `check_cols`
**Goal.** Track only `segment` and `credit_limit`, ignore everything else (so the `is_active` flip of id 15
does *not* create a version).
**Config.** `strategy: check`, `check_cols: [segment, credit_limit]`.
**Expected.** Batch 2: versions only for ids 3 and 12 (id 7 changed `country_code`, not tracked; id 15 changed
`is_active`, not tracked).
**Trap.** `check` compares all `check_cols` every run — fine here, slow on wide tables; prefer `timestamp` when
`modified_at` is trustworthy. Try `check_cols: all` and observe it behaves like A8.

### A11. `dim_customer` (SCD2) built from the snapshot
**Goal.** Type-2 dimension with surrogate key, `valid_from/valid_to`, `is_current`.
**Model sketch.**
```sql
{{ config(materialized='table') }}
with snap as (
    select * from {{ ref('snap_shop__customers') }}
)
,final as (
    select
         {{ surrogate_key(['customer_id', 'dbt_valid_from']) }}                customer_key
        ,customer_id
        ,customer_name, email, country_code, segment, credit_limit, is_active
        ,cast(dbt_valid_from as datetime2(6))                                  valid_from
        ,coalesce(cast(dbt_valid_to as datetime2(6)), cast('9999-12-31' as datetime2(6)))   valid_to
        ,cast(case when dbt_valid_to is null then 1 else 0 end as bit)          is_current
    from snap
)
select * from final
```
**Expected.** 44 rows after batch 2, 40 (or 41 with `new_record` deletes excluded) current.
**Exercise.** Join `fct_orders` to the dim **as of order time** (`o.created_at >= d.valid_from and o.created_at < d.valid_to`)
vs **current** (`is_current = 1`) and explain the revenue-by-segment difference for customer 3.

### A12. `seed` with typed columns
**Goal.** `country_codes`, `order_status` as seeds with `+column_types`.
**Expected.** `char(2)`, `char(3)`, `varchar(100)` etc. in `sys.columns` — not `varchar(8000)`/`varchar(max)`.
**Trap.** Seed inserts are batched with a 2,100-parameter cap; a 16-column seed needs `max_batch_size ≤ 131`.
Set `vars: {max_batch_size: 100}` and watch the log.

### A13. `table_clone` safety copy before a full refresh
**Goal.** Clone `fct_orders` right before `dbt run -s fct_orders --full-refresh`.
**Model.**
```sql
-- models/utilities/bak_fct_orders.sql
{{ config(materialized='table_clone', clone_from='marts.fct_orders', schema='backup') }}
select 1 placeholder
```
Run: `dbt run -s bak_fct_orders && dbt run -s fct_orders --full-refresh`.
**Expected.** Zero-copy clone appears instantly; after the refresh, `select count(*)` on both matches (the refresh
reads the same source). Drop the clone afterwards (clones cost storage once they diverge).
**Exercise.** Corrupt the refresh deliberately (add `where 1=0`), then restore with
`create table marts.fct_orders as clone of backup.bak_fct_orders` after dropping the bad table.

### A14. `ephemeral` — prove it fails, then convert
**Goal.** Set `materialized='ephemeral'` on an intermediate model and run.
**Expected.** Compile error or runtime failure (nested CTE inlining). Convert to `view`; `dbt run` succeeds.
**Lesson.** Document in `dbt_project.yml` comments why `ephemeral` is banned in this project.

### A15. `full_refresh: false` guard on a large fact
**Config.** `{{ config(materialized='incremental', unique_key='order_id', full_refresh=false) }}`
**Expected.** `dbt run --full-refresh` skips this model (log says "skipping full refresh"); the model still
rebuilds if you delete it manually or run with `--vars` override you design.
**Why.** Protects prod facts from an accidental `--full-refresh` on the whole project.

---

## Part B — Model config settings

### B1. `on_schema_change` four ways
Add a new column `channel varchar(20)` to `stg_shop__orders` (hard-code `'web'`) **between** batch 1 and batch 2,
then run `fct_orders` with each setting:

| Setting | Expected on Fabric |
|---|---|
| `ignore` (default) | Run succeeds, new column **not** added; target unchanged |
| `append_new_columns` | `alter table add channel varchar(20) null` → column added, old rows null |
| `sync_all_columns` | Adds new, drops removed; **fails if an existing column's type changed** (no `alter column`) → `--full-refresh` |
| `fail` | Run errors with a schema-change message — the right default for contracted marts |

**Validate.** `select name, system_type_name from sys.dm_exec_describe_first_result_set('select * from marts.fct_orders', null, 0)`.
**Bonus.** Change `currency` from `char(3)` to `varchar(5)` and show `sync_all_columns` failing.

### B2. Model contracts (`contract: {enforced: true}`)
**Goal.** Contract on `fct_orders` with `data_type` per column and `constraints`.
```yaml
models:
  - name: fct_orders
    config:
      contract: {enforced: true}
    columns:
      - name: order_id
        data_type: bigint
        constraints: [{type: not_null}, {type: primary_key, warn_unsupported: false}]
      - name: order_status
        data_type: varchar(20)
```
**Expected.** Run succeeds when types match exactly; change the model to output `order_id` as `int` → build
fails pre-execution with a type mismatch. PK/unique constraints compile to `not enforced`; `not_null` is applied
at CTAS. `warn_unsupported: false` silences the "not enforced" warnings.
**Trap.** `varchar(20)` vs `varchar(8000)` is a mismatch — contracts force you to cast explicitly in the model.

### B3. Schema routing with a custom `generate_schema_name`
**Goal.** Prod → `staging`, `marts`; dev → `dev_<user>_staging`, `dev_<user>_marts`.
**Config.** Macro override (see dbt-fabric-warehouse `assets/macros/generate_schema_name.sql`) + `+schema` per folder.
**Expected.** `dbt run --target dev` creates `dev_jdoe_marts.fct_orders`; `--target prod` creates `marts.fct_orders`.
**Validate.** `select schema_name(schema_id), name from sys.tables`.
**Trap.** Every schema is a Fabric catalog object enumerated at dbt startup; 30 developers × 4 layers = slow
`dbt run` start. Keep layers ≤ 4.

### B4. `+persist_docs` and `+tags`
**Config.**
```yaml
models:
  scenario_dwh:
    marts:
      +persist_docs: {relation: true, columns: true}
      +tags: ['bi']
```
**Expected.** Fabric Warehouse has limited extended-property support: relation/column descriptions may be
**silently not persisted**. Verify with `sys.extended_properties`; document the outcome. Tags work normally:
`dbt build -s tag:bi`.

### B5. `+grants` (unsupported) → grants in `post_hook`
**Goal.** Give `r_bi_reader` select on every mart.
**Config.** `+grants: {select: ['r_bi_reader']}` → observe adapter warning / no-op. Replace with
`+post_hook: "grant select on {{ this }} to [r_bi_reader]"` on the marts folder.
**Expected.** After each run the grant exists (`sys.database_permissions`). Needed because `table` drops/renames.
**Trap.** The identity running dbt must be workspace Admin/Member/Contributor to grant; a Viewer can't.

### B6. Pre/post hooks for statistics and `NOT ENFORCED` constraints
**Goal.** Every mart gets `update statistics` and PK/FK metadata after build.
**Config.** Folder-level `+post_hook` list; per-model `constraints` via contracts (B2) or hooks (A2).
**Expected.** `sys.dm_db_stats_properties` shows `last_updated` ≈ run time; `sys.foreign_keys` lists
`fk_fct_orders_customer` with `is_not_trusted = 1`.
**Exercise.** Remove the hook, load batch 2, run the A-scenarios and compare `queryinsights` elapsed times
for `fct_orders` merge with vs without fresh stats.

### B7. `incremental_predicates` to limit the merge scan
**Config.**
```sql
{{ config(
    materialized='incremental',
    unique_key='order_id',
    incremental_predicates=["DBT_INTERNAL_DEST.created_at >= dateadd(day, -60, sysutcdatetime())"]
) }}
```
**Expected.** The generated `MERGE` carries the predicate on the target; order 999 (created 15 Jan, > 60 days
old) is **inserted again instead of matched** → duplicate key. This is the classic predicate-vs-late-arriving
conflict; fix by widening the window or predicating on `updated_at`.
**Validate.** `select order_id, count(*) from marts.fct_orders group by order_id having count(*) > 1`.

### B8. `vars` for lookback and environment behaviour
**Config.** `vars: {lookback_days: 3}` in `dbt_project.yml`; override per run `--vars '{lookback_days: 30}'`.
**Expected.** With `lookback_days: 0` and batch 2, status updates whose `updated_at` is older than the max in
the target are missed → prove it by setting the var to 0 and checking 6 vs fewer status changes.

### B9. Source freshness + `loaded_at_field`
**Config.**
```yaml
sources:
  - name: shop
    schema: raw
    loaded_at_field: updated_at
    freshness: {warn_after: {count: 24, period: hour}, error_after: {count: 48, period: hour}}
    tables: [{name: orders}, {name: customers, loaded_at_field: modified_at}, {name: events, loaded_at_field: event_at}]
```
**Expected.** `dbt source freshness` after batch 1 (max `updated_at` = 2 Mar 04:00) errors if you run it later
than 4 Mar. Override the clock with `--vars` isn't possible — instead discuss how to handle static test data
(set `freshness: null` for the tutorial, keep it in prod).

### B10. Tests: `unique`, `not_null`, `relationships`, `accepted_values`, `dbt_utils`-free custom tests
**Goal.** Full test coverage on marts without `dbt_utils` (unsupported).
```yaml
  - name: fct_orders
    columns:
      - name: order_id
        tests: [unique, not_null]
      - name: customer_id
        tests:
          - relationships: {to: ref('dim_customer'), field: customer_id}
      - name: order_status
        tests:
          - accepted_values: {values: ['new','paid','shipped','delivered','cancelled','refunded']}
```
**Expected.** `relationships` **fails after batch 2** if `dim_customer` drops hard-deleted customer 40 while
`fct_orders` still references it → decide: keep deleted customers in the dim (A9) or `severity: warn`.
**Custom singular test:** `tests/assert_no_future_orders.sql` → `select * from {{ ref('fct_orders') }} where created_at > sysutcdatetime()`.
**Trap.** `dbt_utils.unique_combination_of_columns` is unavailable; write `tests/generic/test_unique_combination.sql`
with a `group by ... having count(*) > 1` body, or use `tsql_utils`.

### B11. `store_failures` and test schemas
**Config.** `tests: {+store_failures: true, +schema: test_failures}`.
**Expected.** Failed test rows land in `dev_jdoe_test_failures.<test_name>` tables; on Fabric these are CTAS
tables and accumulate — add a cleanup `on-run-end` hook or `dbt run-operation` that drops them.

### B12. Soft deletes end-to-end
**Goal.** Propagate `orders.is_deleted = 1` (batch 2) correctly through `fct_orders` and downstream aggregates.
**Options to implement and compare:**
1. Keep the row, expose `is_deleted`, filter in marts/semantic model.
2. `merge` with a custom macro adding `when matched and src.is_deleted = 1 then delete`.
3. `delete+insert` by `order_id` (removes then re-inserts only non-deleted).
**Expected.** Option 1: 158 rows, 1 flagged. Option 2: 157 rows. Option 3: 157 rows but every touched order
row is rewritten.
**Validate.** `select count(*), sum(cast(is_deleted as int)) from marts.fct_orders`.

### B13. Late-arriving facts vs dimension (early-arriving fact)
**Goal.** Order 999 references customer 5 (exists) — fine. Now edit batch 2 so a new order references
customer **42** (does not exist yet).
**Expected.** `relationships` test fails; choose a pattern: (a) `-1` "unknown" dim member via `coalesce`, (b)
inferred-member insert in the dim, (c) quarantine table. Implement (a) with a seed row `customer_id = -1`.

### B14. Currency conversion with restated rates (A6 downstream)
**Goal.** `fct_order_lines_eur` joining lines to `fct_fx_rates` on `(currency, cast(created_at as date))`.
Materialize as `incremental merge` on `(order_id, line_no)`.
**Expected.** After batch 2, lines from 26–28 Feb in USD/GBP have stale EUR amounts **unless** the model's
incremental filter also re-processes lines whose rate changed. Implement a second predicate:
`or cast(created_at as date) in (select rate_date from {{ ref('fct_fx_rates') }} where <restated-flag>)`.
Discuss why restatements argue for a `table` rebuild of this mart instead.

### B15. `agg_daily_revenue` as `table` vs `incremental` — pick by evidence
**Goal.** Build the daily aggregate both ways; compare run time and CU from `queryinsights`.
**Expected.** On this dataset `table` wins (tiny data, rebuild is cheaper than merge bookkeeping). State the
rule: incremental pays off only when the fact is large **and** the aggregate grain lets you re-aggregate just
the affected days (`delete+insert` by `order_date` is the right strategy for an aggregate, not `merge`).

### B16. Warehouse snapshots around a run (adapter feature)
**Config.** Profile: `workspace_id`, `warehouse_snapshot_name: wh_scenarios_stable`.
**Expected.** `dbt run` creates/refreshes a Fabric warehouse snapshot item before/after the run; BI reads the
snapshot while the load happens. Needs item-creation rights; verify the adapter version supports it.

### B17. CI-style `state:modified+` + `defer`
**Goal.** Only rebuild what changed. Keep `target/manifest.json` from the batch-1 run as `prod_state/`.
Change `stg_shop__orders` (add `channel`), then `dbt build -s state:modified+ --defer --state prod_state`.
**Expected.** Only `stg_shop__orders` and its descendants (`fct_orders`, aggregates) run; `dim_product` is
skipped; deferred refs point to the prod schema.

### B18. `dbt clone` for CI schema setup
Run `dbt clone --state prod_state -s marts` → each mart appears in the CI schema as a zero-copy
`as clone of`, letting CI test a single changed model against real data without rebuilding the DAG.

---

## Part C — Debug & "what went wrong" drills (expected failures)

| # | Do this | You will see | Fix |
|---|---|---|---|
| C1 | Use `limit 10` in a model | Parse error | `top (10)` |
| C2 | Cast to `nvarchar(50)` in staging | Type not supported | `varchar(50)` |
| C3 | `order by` inside a CTE | Error unless `top`/`offset` | Remove |
| C4 | `with recursive` date spine | Not supported | `utilities/util_date_spine` via `row_number` |
| C5 | Join `stg_customers.country_code` (raw, mixed case) to `country_codes.iso2` | Every 7th customer missing | Normalise with `upper(trim())` |
| C6 | `merge` without the `deduped` CTE on batch 2 orders | "attempted to update the same row more than once" | Dedupe source |
| C7 | `sync_all_columns` after changing a column type | Alter column unsupported | `--full-refresh` |
| C8 | Snapshot from the raw table with a `NOT NULL` column | Snapshot DDL fails | Snapshot from staging view |
| C9 | Declare `+grants` | Warning / no-op | `post_hook` grant |
| C10 | Run dbt as a Viewer identity | `CREATE TABLE permission denied` | Contributor role |
| C11 | `datetime2(7)` in a contract | Rejected | `datetime2(6)` |
| C12 | `select *` from a Lakehouse endpoint table whose Delta has column mapping (old tenant) | Table missing on endpoint | Fix table in Spark; refresh endpoint metadata |
| C13 | Two pipelines run `fct_orders` concurrently | Snapshot-isolation conflict | Serialise in orchestrator |
| C14 | Wide seed (16 cols) with default batch size | Parameter limit error | `max_batch_size` var |
| C15 | Incremental model first run with `is_incremental()` filter only | Works (filter skipped on first run); second run with empty `{{ this }}` → `max()` null → full reload | Guard with `coalesce(max(...), '1900-01-01')` |

---

## Part D — Answer key (batch 1 → batch 2 deltas to check against)

| Metric | After batch 1 | After batch 2 (correct implementation) |
|---|---|---|
| `fct_orders` rows (merge, soft-delete kept) | 152 | 158 |
| `fct_orders` distinct `order_id` | 152 | 158 |
| `fct_orders` status changes applied | — | 6 |
| `fct_orders` `is_deleted = 1` | 0 | 1 |
| `fct_order_lines` rows | 385 | 391 |
| `fct_order_lines` `quantity = 9` | 0 | 1 |
| `fct_events` (append) rows / distinct | 367 / 367 | 433 / 413 |
| `fct_events` (merge or microbatch+key) rows | 367 | 413 |
| `fct_fx_rates` rows | 84 | 87 |
| `snap_shop__customers` rows (timestamp) | 40 | 44 (+1 with `hard_deletes: new_record`) |
| `snap_shop__customers` rows (check: segment, credit_limit) | 40 | 42 |
| `dim_customer` current rows | 40 | 40 (41 with 41 in, 40 kept as current when no hard-delete handling) |
| `dim_product` discontinued | 0 | 1 |
| Customers with mixed-case `country_code` in raw | 5 (ids 7,14,21,28,35) | 5 |

Counts for generated tables are exact for the shipped CSVs (`generate_data.py`, seed 42). If you regenerate
with a different seed the structure holds but the numbers move.

---

## Part E — Suggested learning path

1. A1 → A2 → A12 (layers, casting, seeds)
2. A3 → C6 → A4 (merge mechanics)
3. A5 → A7 (append vs microbatch; dedupe)
4. A6 → B14 → B15 (partition reloads, restatements, aggregate strategy)
5. A8 → A9 → A10 → A11 → B13 (SCD2 end-to-end)
6. B1 → B2 → B7 → B8 (schema evolution, contracts, predicates, vars)
7. B3 → B5 → B6 → B9 → B10 → B11 (project hygiene and tests)
8. A13 → A15 → B16 → B17 → B18 (safety and CI)
9. Part C as a rapid-fire quiz.
