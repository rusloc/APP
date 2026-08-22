# Project conventions: layout, naming, YAML, schemas

These conventions exist so that any model can be located, understood and tested by someone who has never seen it. They follow dbt Labs' "How we structure our dbt projects" guidance, adjusted for Fabric.

## Layers

| Layer | Folder | Prefix | Materialization | Responsibility |
|---|---|---|---|---|
| Sources | `models/staging/<source>/_<source>__sources.yml` | — | — | Declare raw tables, freshness, loaded_at |
| Staging | `models/staging/<source>/` | `stg_<source>__<entity>` | `view` | 1:1 with a source table. Rename, cast, trim, lowercase, no joins, no aggregation |
| Intermediate | `models/intermediate/<domain>/` | `int_<entity>_<verb>` | `view` (or `table` if reused heavily) | Joins, pivots, deduplication, business logic that isn't a final mart |
| Marts | `models/marts/<domain>/` | `dim_<entity>`, `fct_<event>`, `agg_<grain>` | `table` / `incremental` | Star schema objects consumed by Power BI and analysts |
| Snapshots | `snapshots/` | `snap_<source>__<entity>` | snapshot | SCD2 capture of mutable source rows |
| Seeds | `seeds/` | plain name, e.g. `country_codes` | seed | Small static reference data (<~5k rows) |
| Utilities | `models/utilities/` | `util_<name>` | `table` | Date spine, number spine |

Rules that keep the DAG healthy:
- `source()` only in staging. `ref()` everywhere else.
- Staging never references another staging model. Intermediate never references marts. Marts never reference sources.
- One grain per model; state it in the YAML description ("one row per order line").
- Intermediate models are not for end users — exclude their schema from Power BI access.

## Naming

- Files and objects: `lower_snake_case`, ASCII only. Double underscore separates source system from entity in staging.
- Columns: `lower_snake_case`. Keys end in `_key` (surrogate) or `_id` (natural/business). Booleans start with `is_`/`has_`. Dates end in `_date`, timestamps in `_at`, amounts in `_amount`, counts in `_count`.
- Surrogate key of a dim is `<entity>_key`; the fact carries the same column name as its FK.
- Avoid reserved words as column names (`order`, `user`, `group`, `date`, `key`, `value`, `name` are the usual offenders) — if unavoidable, alias in staging.
- YAML files: `_<source>__sources.yml`, `_<source>__models.yml`, `_<domain>__models.yml`. Leading underscore keeps them at the top of the folder.

## Schemas in the warehouse

dbt's default `generate_schema_name` concatenates `target.schema` + custom schema (`dbo_staging`). That's rarely what a DWH wants. Use the override in `assets/macros/generate_schema_name.sql`:

- **prod** target → custom schema exactly as configured (`staging`, `intermediate`, `sales`, `finance`)
- any other target → `<target.schema>_<custom_schema>` (`dev_jdoe_sales`) so every developer and CI run is isolated in the same warehouse

Set per-folder schemas in `dbt_project.yml`:

```yaml
models:
  my_dwh:
    staging:      {+schema: staging,      +materialized: view}
    intermediate: {+schema: intermediate, +materialized: view}
    marts:        {+schema: marts,        +materialized: table}
    utilities:    {+schema: utilities,    +materialized: table}
```

Domain sub-schemas (`marts_sales`) are fine; keep the count small because every schema is a Fabric catalog object that dbt lists on startup.

## YAML standards

Every model gets an entry with `description`, every column gets `description` plus at least one test where applicable:

```yaml
version: 2

models:
  - name: fct_orders
    description: One row per order line. Grain = order_id + order_line_number.
    config:
      contract: {enforced: true}
      tags: [sales, daily]
    columns:
      - name: order_line_key
        description: Surrogate key (MD5 of order_id + order_line_number).
        data_type: char(32)
        tests: [unique, not_null]
      - name: customer_key
        data_type: char(32)
        tests:
          - not_null
          - relationships:
              arguments:
                to: ref('dim_customer')
                field: customer_key
      - name: order_status
        data_type: varchar(20)
        tests:
          - accepted_values:
              arguments:
                values: ['placed', 'shipped', 'completed', 'returned']
```

- `data_type` values are Fabric types (`char(32)`, `varchar(100)`, `datetime2(6)`, `bigint`, `decimal(18,2)`, `bit`).
- Contracts (`enforced: true`) are strongly recommended on marts: they fail the build if a column type drifts, which matters on Fabric because `alter column` is limited.
- From dbt 1.10+, generic test parameters go under `arguments:` (the flat form is deprecated).
- Tests use Fabric-safe SQL. The built-in four (`unique`, `not_null`, `accepted_values`, `relationships`) work. Custom generic tests must follow `fabric-tsql-rules.md`.
- Use `severity: warn` + `warn_if`/`error_if` for soft checks on volume-based tests.

## Sources

```yaml
sources:
  - name: erp
    description: Raw ERP extract landed by Fabric pipeline.
    database: lake_raw        # another warehouse in the same workspace, or omit for same warehouse
    schema: raw_erp
    loaded_at_field: _loaded_at
    freshness:
      warn_after:  {count: 12, period: hour}
      error_after: {count: 36, period: hour}
    tables:
      - name: sales_order_header
        identifier: SalesOrderHeader     # real object name if casing/name differs
        columns:
          - name: SalesOrderID
            tests: [not_null]
```

- Identifiers are **case-sensitive** on Fabric; `identifier:` must match the real name exactly.
- If raw data lives in a **Lakehouse**, reference it through its SQL analytics endpoint three-part name with `database: <lakehouse_name>`; reads are fine, dbt just can't write there.

## Tags and selection

Standard tags: `daily`, `hourly`, `critical`, `pii`, plus domain tags. CI and scheduled jobs select by tag (`dbt build -s tag:daily`). Keep `critical` for models whose failure should page someone.

## Model SQL skeleton

```sql
{{
    config(
        materialized = 'incremental',
        unique_key   = 'order_line_key',
        on_schema_change = 'append_new_columns',
        tags = ['sales', 'daily']
    )
}}

with orders as (

    select * from {{ ref('stg_erp__sales_order_header') }}

),

lines as (

    select * from {{ ref('stg_erp__sales_order_detail') }}
    {% if is_incremental() %}
    where modified_at > (select dateadd(day, -3, max(modified_at)) from {{ this }})
    {% endif %}

),

joined as (

    select
        {{ surrogate_key(['l.sales_order_id', 'l.sales_order_detail_id']) }} as order_line_key,
        o.customer_key,
        cast(o.order_date as date)                     as order_date,
        cast(l.order_qty as int)                       as order_quantity,
        cast(l.unit_price as decimal(18, 2))           as unit_price_amount,
        cast(l.order_qty * l.unit_price as decimal(18, 2)) as line_total_amount,
        l.modified_at
    from lines as l
    inner join orders as o
        on l.sales_order_id = o.sales_order_id

),

final as (

    select * from joined

)

select * from final
```

Notes on the skeleton:
- Config block first, blank line, then CTEs separated by blank lines; `final` CTE is mandatory so the last statement is always `select * from final`.
- Aliases are required on every joined table; explicit `inner join`/`left join`, never bare `join`.
- The incremental filter uses a lookback window, not a raw `max()`, because late-arriving updates are common in ERP extracts.
