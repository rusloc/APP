# Data warehouse patterns on Fabric with dbt

Kimball-style dimensional modelling, implemented with the constraints of Fabric Warehouse (no identity in CTAS, no enforced constraints, case-sensitive collation, Delta storage).

## Surrogate keys

Hash the business key(s). Deterministic, parallel-safe, survives full refreshes and lets facts and dims be built independently.

Macro (ships in `assets/macros/surrogate_key.sql`; `tsql_utils.surrogate_key` is equivalent):

```sql
{% macro surrogate_key(columns) -%}
convert(char(32), hashbytes('MD5', concat_ws('|',
    {%- for col in columns %}
    coalesce(cast({{ col }} as varchar(8000)), '^^')
    {%- if not loop.last %}, {% endif %}
    {%- endfor %}
)), 2)
{%- endmacro %}
```

- `'^^'` sentinel distinguishes null from empty string.
- Cast numbers/dates to `varchar` before hashing so `1` and `1.0` agree — decide on a canonical format (`format(d, 'yyyy-MM-dd')`) for dates.
- Normalize case (`upper(trim(x))`) on text business keys before hashing, otherwise the same customer with different casing gets two keys.
- Every dim includes an **unknown member** row: key = `surrogate_key(['-1'])` or a fixed `'00000000000000000000000000000000'`, all attributes `'Unknown'`. Facts `coalesce` missing FK lookups to it so `not_null` + `relationships` tests pass and Power BI never shows blanks.

Use `row_number()` only for sequential ints that must be stable across runs (rare) — and then persist via an incremental `append` model so numbers don't shuffle.

## Dimension template (type 1)

```sql
{{ config(materialized='table', tags=['marts']) }}

with customers as (
    select * from {{ ref('stg_erp__customer') }}
),

unknown_member as (
    select
        '00000000000000000000000000000000' as customer_key,
        cast(-1 as bigint)                 as customer_id,
        cast('Unknown' as varchar(100))    as customer_name,
        cast('Unknown' as varchar(50))     as customer_segment,
        cast(null as date)                 as customer_since_date
),

dimension as (
    select
        {{ surrogate_key(['customer_id']) }}        as customer_key,
        customer_id,
        customer_name,
        customer_segment,
        customer_since_date
    from customers
),

final as (
    select * from unknown_member
    union all
    select * from dimension
)

select * from final
```

Column order and types in `unknown_member` must match exactly — Fabric `union all` is strict.

## Dimension type 2 (from a snapshot)

```sql
with snap as (
    select * from {{ ref('snap_erp__customer') }}
),

final as (
    select
        {{ surrogate_key(['customer_id', 'dbt_valid_from']) }}          as customer_key,
        {{ surrogate_key(['customer_id']) }}                            as customer_durable_key,
        customer_id,
        customer_name,
        customer_segment,
        cast(dbt_valid_from as datetime2(6))                            as valid_from_at,
        cast(coalesce(dbt_valid_to, '9999-12-31') as datetime2(6))      as valid_to_at,
        cast(case when dbt_valid_to is null then 1 else 0 end as bit)   as is_current
    from snap
)

select * from final
```

Facts resolve the SCD2 key with a range join on the event timestamp:

```sql
left join {{ ref('dim_customer') }} as c
    on  c.customer_id = o.customer_id
    and o.order_at >= c.valid_from_at
    and o.order_at <  c.valid_to_at
```

Add a singular test that no `customer_id` has overlapping `[valid_from_at, valid_to_at)` ranges.

## Date dimension

No `generate_series`. Build a spine with a recursive-free approach — a cross join of small numeric CTEs (each 10 rows) or `tsql_utils.date_spine`. Materialize as `table` in `utilities`, key as `int` `yyyymmdd` (the one place an int key beats a hash: it's readable and Power BI date tables like it).

```sql
with numbers as (
    select top (40000) row_number() over (order by (select null)) - 1 as n
    from sys.all_columns as a cross join sys.all_columns as b
),
dates as (
    select dateadd(day, n, cast('{{ var("date_dim_start", "2015-01-01") }}' as date)) as date_day from numbers
),
final as (
    select
        cast(format(date_day, 'yyyyMMdd') as int) as date_key,
        date_day,
        year(date_day) as year_number,
        datepart(quarter, date_day) as quarter_number,
        month(date_day) as month_number,
        datename(month, date_day) as month_name,
        datepart(iso_week, date_day) as iso_week_number,
        datepart(weekday, date_day) as weekday_number,
        cast(case when datepart(weekday, date_day) in (1, 7) then 1 else 0 end as bit) as is_weekend
    from dates
    where date_day <= cast('{{ var("date_dim_end", "2035-12-31") }}' as date)
)
select * from final
```

`datepart(weekday)` depends on `@@datefirst`; set it explicitly with `datediff(day, '1900-01-01', date_day) % 7` if locale matters.

## Fact patterns

- **Transaction fact** → `incremental` merge keyed on the source transaction key, lookback-window filter, FK columns resolved via dims, measures cast to `decimal(18,2)`/`bigint`.
- **Periodic snapshot fact** (daily balances) → `incremental` with `delete+insert` keyed on `snapshot_date` so a re-run of a day replaces it cleanly.
- **Accumulating snapshot** (order lifecycle) → `merge` with `merge_update_columns` listing the milestone dates.
- **Factless fact** → `append`.

Always carry the degenerate dimensions (order number, invoice number) on the fact and keep the grain statement in YAML.

## Constraints for Power BI (metadata only)

Power BI Direct Lake / import can auto-detect relationships from `NOT ENFORCED` keys. Re-create them after every table build with a post-hook:

```sql
{{ config(
    post_hook=[
        "{{ add_pk('fct_orders', 'order_line_key') }}",
        "{{ add_fk('fct_orders', 'customer_key', 'dim_customer', 'customer_key') }}"
    ]
) }}
```

Macros in `assets/macros/constraints.sql` emit
`alter table {{ this }} add constraint pk_<table> primary key nonclustered (<col>) not enforced;` guarded by an `if not exists (select 1 from sys.key_constraints …)` check. Drop-and-recreate is necessary for `table` materialization because the rename loses the constraint; for `incremental` it persists.

Remember these constraints do nothing for integrity — the `unique`/`not_null`/`relationships` tests in YAML are what actually catch duplicates and orphans. Fail the build on those for marts.

## Layered testing strategy

| Layer | Tests |
|---|---|
| Sources | `not_null` on natural keys, freshness |
| Staging | `unique` + `not_null` on the natural key; `accepted_values` on normalized codes |
| Intermediate | row-count parity tests against staging where transformations shouldn't drop rows |
| Marts | `unique`/`not_null` surrogate keys, `relationships` for every FK, `accepted_values`, contracts; singular tests for business invariants (e.g. sum of line totals = header total) |

## Audit columns

Add to every mart: `dbt_loaded_at datetime2(6)` = `cast(sysutcdatetime() as datetime2(6))` and `dbt_invocation_id varchar(36)` = `'{{ invocation_id }}'`. Cheap, and invaluable when a Power BI number is questioned.
