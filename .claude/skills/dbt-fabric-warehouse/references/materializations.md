# Materializations on dbt-fabric

What each materialization actually does on Fabric Warehouse, when to use it, and the traps.

## view
- `create view` over the compiled select. Fabric views are not materialized and carry no statistics of their own; heavy intermediate views stacked five deep get slow. If an `int_` view is referenced by more than two marts or does a large join, promote it to `table`.
- Views inherit the case-sensitive collation quirks of their base tables.
- `order by` is illegal inside a view.

## table (default)
- Adapter flow: create a temporary relation via `create table ... as select`, drop the old, rename the new. This is *not* atomic — readers may see a missing table for a moment. For BI-facing tables with strict availability, prefer `incremental` (which updates in place) or schedule full rebuilds off-hours.
- Re-creating a table drops any `NOT ENFORCED` constraints; re-add them in a `post_hook` (see `dwh-patterns.md`).
- `table_type`, `index`, `as_columnstore` configs from `dbt-sqlserver` are ignored here.

## incremental
Default strategy is **`merge`** (requires `unique_key`). Also available: `append`, `delete+insert`, `microbatch`.

```sql
{{ config(
    materialized='incremental',
    incremental_strategy='merge',          -- default; listed for clarity
    unique_key=['order_id', 'line_no'],    -- list OK
    merge_update_columns=['status', 'amount', 'updated_at'],   -- optional: restrict updated cols
    on_schema_change='append_new_columns'
) }}
```

### Choosing a strategy
| Strategy | Use when | Fabric notes |
|---|---|---|
| `merge` | Upserts keyed by business key (facts with updates, dims without history) | Uses T-SQL `MERGE`; keep key narrow; source must have unique keys or MERGE errors with "attempted to update the same row twice" |
| `append` | Immutable events (logs, clickstream) | Cheapest; no `unique_key` needed; duplicates are your problem |
| `delete+insert` | Partition-style reload by key set (e.g. reload all rows for affected dates) | Set `unique_key` to the partition column(s); two statements, not atomic |
| `microbatch` | Large time-series facts you want processed per day/hour with retries | Needs `event_time`, `batch_size`, `begin`; without `unique_key` behaves as append per batch |

### Incremental predicate patterns
Use a lookback, and guard the first run:

```sql
{% if is_incremental() %}
where source_updated_at >= (
    select dateadd(day, -{{ var('lookback_days', 3) }}, max(source_updated_at))
    from {{ this }}
)
{% endif %}
```

For microbatch, don't write the filter yourself — dbt injects it from `event_time`:

```sql
{{ config(materialized='incremental', incremental_strategy='microbatch',
          event_time='event_at', batch_size='day', begin='2024-01-01', unique_key='event_key') }}
select ... from {{ ref('stg_app__events') }}
```

### Schema changes
- `append_new_columns` works (ALTER TABLE ADD nullable column is supported).
- `sync_all_columns` can fail if a type changes (ALTER COLUMN is preview-only). When column types change, run `dbt run -s model --full-refresh`.
- `fail` is a fine default for marts with contracts.

### Full refresh safety
`--full-refresh` on an incremental model drops and rebuilds. Before doing so on a large prod fact, take a `table_clone` copy (below) or rely on a warehouse snapshot.

## snapshot (SCD2)
```yaml
# snapshots/snap_erp__customer.yml  (dbt ≥1.9 YAML snapshots)
snapshots:
  - name: snap_erp__customer
    relation: source('erp', 'customer')
    config:
      schema: snapshots
      unique_key: customer_id
      strategy: timestamp
      updated_at: modified_at
      hard_deletes: new_record       # optional: track deletes
```
- Source columns can't carry constraints (e.g. `NOT NULL`) or the snapshot fails; snapshot from a staging **view** if the raw table has constraints.
- `strategy: check` with `check_cols` works but scans all columns every run; prefer `timestamp` when a reliable `modified_at` exists.
- dbt's `dbt_valid_from`/`dbt_valid_to` are `datetime2`; build dims off the snapshot with `coalesce(dbt_valid_to, cast('9999-12-31' as datetime2(6)))`.
- Run snapshots *before* models in any schedule (`dbt snapshot && dbt build`).

## seed
- Loaded via batched `INSERT` statements, max 2,100 parameters per statement → small seeds only. Set `vars: {max_batch_size: 200}` if a wide seed errors.
- Set column types explicitly; otherwise everything lands as `varchar(…)`:
```yaml
seeds:
  my_dwh:
    country_codes:
      +column_types: {iso2: 'char(2)', iso3: 'char(3)', country_name: 'varchar(100)'}
```
- Seeds with >~5k rows or that change often belong in a source table loaded by a pipeline, not in git.

## table_clone (adapter-specific)
```sql
{{ config(materialized='table_clone', clone_from='marts.fct_orders') }}
select 1 as placeholder   -- body is ignored
```
Zero-copy clone of an existing table at the time of the run. Use it for a pre-deploy safety copy, for giving analysts a frozen dataset, or in CI to clone prod tables into the CI schema instead of rebuilding them.

## ephemeral — do not use
Not supported; the adapter can't reliably inline CTEs. Convert to `view`.

## Warehouse snapshots (Fabric feature, optional)
Add `workspace_id` and `warehouse_snapshot_name` to the profile and the adapter creates a Fabric warehouse snapshot before/after `run`/`build`/`snapshot`, giving a stable read copy during loads and a rollback point. Needs the identity to have item-creation rights in the workspace.

## Hooks
- `pre_hook`/`post_hook` run as separate statements; use them for `NOT ENFORCED` constraints, `update statistics`, or a `grant` (explicit T-SQL, since `+grants` is unsupported).
- `on-run-end` hooks are useful for logging run results into an audit table: `{{ log_run_results(results) }}` style macro writing to `utilities.dbt_run_log`.
