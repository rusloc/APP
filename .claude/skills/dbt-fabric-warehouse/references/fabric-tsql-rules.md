# Fabric Warehouse T-SQL rules for dbt models

Fabric Warehouse runs a T-SQL dialect on a distributed Delta/Parquet engine. It borrows SQL Server syntax but not its full feature set, and several defaults (collation, type set, constraints) differ in ways that silently break warehouse logic. Treat this file as the dialect contract for every model, macro, test and snapshot.

## 1. Data types

Only these may be **persisted** in tables/views (others can still be used in variables inside macros or `run-operation` procs):

| Use | Notes |
|---|---|
| `bit` | booleans; cast `'Y'/'N'`, `1/0` explicitly |
| `tinyint`, `smallint`, `int`, `bigint` | prefer `bigint` for keys/counters |
| `decimal(p,s)` / `numeric(p,s)` | money, rates; always specify p,s |
| `float`, `real` | measurements only, never money |
| `date` | |
| `time(6)`, `datetime2(6)` | max 6 fractional digits; `datetime2(7)` is rejected |
| `char(n)`, `varchar(n)` up to 8000; `varchar(max)` | storage cap 16 MB for `varchar(max)` |
| `varbinary(n)` / `varbinary(max)` | hashes |
| `uniqueidentifier` | stored as binary in Delta; not readable from the SQL analytics endpoint / Lakehouse — avoid as a join key across items |

**Not allowed to persist:** `nvarchar`, `nchar`, `ntext`, `text`, `image`, `datetime`, `smalldatetime`, `datetimeoffset`, `money`, `smallmoney`, `xml`, `json` (as a type), `geography`, `geometry`, `hierarchyid`, `sql_variant`, `timestamp/rowversion`, user-defined types.

Practical consequences:
- `varchar` is UTF-8 under the default collation, so Unicode text fits in `varchar` — there's no need for `nvarchar`, and `N'...'` literals should be plain `'...'`.
- Cast `datetime` sources to `datetime2(6)`: `cast(x as datetime2(6))`.
- `getdate()` returns `datetime`; wrap it: `cast(getdate() as datetime2(6))` or use `sysdatetime()`.
- Staging models **must** cast every column explicitly so downstream models never inherit an unsupported type through CTAS.

## 2. Collation and string comparison

Default warehouse collation is `Latin1_General_100_BIN2_UTF8`: binary, **case-sensitive, accent-sensitive**. A warehouse can be created case-insensitive (`Latin1_General_100_CI_AS_KS_WS_SC_UTF8`) but assume the default unless the user says otherwise.

- `where status = 'active'` will not match `'Active'`. Normalize in staging: `lower(trim(status)) as status`.
- Join keys that come from different systems with different casing must be normalized on both sides, ideally once in staging.
- `group by` and `distinct` are case-sensitive too — `'Berlin'` and `'berlin'` become two rows.
- `like` is case-sensitive. Use `lower(col) like '%x%'`.
- `collate` clauses are allowed inline for one-off comparisons but don't scatter them; fix at staging.

## 3. Syntax differences vs. ANSI / other dbt warehouses

| Don't write | Write instead |
|---|---|
| `limit 10` | `select top (10) ...` or `order by ... offset 0 rows fetch next 10 rows only` |
| `col::int`, `int(col)` | `cast(col as int)` / `try_cast(col as int)` |
| `"quoted identifier"` | `[quoted identifier]` (avoid by using lower_snake_case names) |
| `true` / `false` literals | `1` / `0`, or `cast(1 as bit)` |
| `coalesce(a, b)` is fine; `ifnull` | `isnull(a, b)` or `coalesce` |
| `now()`, `current_timestamp()` (with parens) | `current_timestamp`, `sysdatetime()`, `sysutcdatetime()` |
| `date_trunc('month', d)` | `datetrunc(month, d)` (supported) or `datefromparts(year(d), month(d), 1)` |
| `dateadd('day', 1, d)` | `dateadd(day, 1, d)` — interval is an unquoted keyword |
| `extract(year from d)` | `year(d)` / `datepart(year, d)` |
| `split_part`, `regexp_*` | `string_split` (table-valued, limited), `charindex`/`substring`; no regex support |
| `ilike` | `lower(a) like lower(b)` |
| `concat(a, '|', b)` for keys | `concat_ws('|', a, b)` (null-safe) |
| `md5(x)` | `convert(varchar(32), hashbytes('MD5', x), 2)` — or use `tsql_utils.surrogate_key` |
| `create table ... as select` (Snowflake style) | dbt handles CTAS; Fabric supports `create table as select` natively and the adapter uses it |
| `with recursive` | not supported — recursive CTEs are unavailable; use iterative macros or a seeded hierarchy |
| `qualify` | wrap in a CTE and filter on the window column |
| `interval '1 day'` | `dateadd(day, 1, ...)` |
| `nullif`, `iif`, `case` | all fine |
| `string_agg(x, ',') within group (order by ...)` | supported |
| `pivot` / `unpivot` | supported; prefer explicit `case` aggregates for readability |
| `merge` | supported (GA) — the adapter uses it for incremental merge |
| `select into` | supported but never used in dbt models |

### CTEs
- Flat, sequential chains are fine and are the house style.
- **Nested CTEs** (a `with` inside a CTE body or inside a subquery) fail or produce wrong plans in the adapter's materialization wrappers. Split into separate CTEs or separate models.
- A CTE cannot be referenced before it's defined and cannot reference itself.
- Every CTE should end with a clean column list; `select *` inside CTEs is acceptable only in staging where the column list is defined once.

### ORDER BY
- Illegal in views, CTEs, derived tables and subqueries unless combined with `top`/`offset`. Don't add `order by` to "make the output nice" — put it in an analysis or the BI layer.

### Temp tables and variables
- `#temp` tables, `declare @var` and table variables work in stored procedures and `run-operation` macros. Don't use them in models; dbt models are single `select` statements.

### Transactions
- Explicit `begin tran` / `commit` is supported for DML and limited DDL. The adapter manages transactions; don't add them inside models or pre/post-hooks.

## 4. Things that don't exist on Fabric Warehouse

- **Indexes** (clustered, nonclustered, columnstore options): config is ignored. Don't write `create index` hooks.
- **Enforced constraints:** `primary key`, `unique`, `foreign key` must be `nonclustered, not enforced`. They're metadata for BI tools, not integrity.
- **Computed columns, sparse columns, partitioned tables, materialized/indexed views, triggers, sequences** (check the release plan — sequences may arrive; assume absent).
- **`IDENTITY`** — became available late 2025 but only on `create table` column definitions; dbt's CTAS materializations don't define columns, so a model can't rely on it. Use hashed or `row_number()` surrogate keys.
- **Cross-database queries to non-Fabric sources.** Cross-*warehouse* queries within the same workspace are supported via three-part names (`[warehouse].[schema].[table]`); set `database:` in `sources.yml`/model config. Cross-region is not.
- **Grants via dbt config** (`+grants:`) — unsupported; manage security in the Fabric portal or via `run-operation` with explicit `grant` statements.
- **`dbt_utils` package** — most macros assume non-T-SQL. Use `tsql-utils`.
- **Linked servers, OPENROWSET to arbitrary locations** (OPENROWSET works for OneLake/ADLS Parquet/CSV — useful for *sources*, not models).
- **ALTER TABLE** beyond add nullable column / drop column / add-drop NOT ENFORCED constraints. Consequence: `on_schema_change: 'append_new_columns'` works; `sync_all_columns` may fail when a type changes. Prefer `--full-refresh` when the shape of an incremental model changes.

## 5. Null and key hygiene

- `concat` treats null as empty string; `+` propagates null. For composite keys use `concat_ws('|', ...)`, and for business keys that may be null, `coalesce(cast(col as varchar(50)), '')`.
- Hash keys: `convert(char(32), hashbytes('MD5', concat_ws('|', a, b)), 2)` for 32-char hex, or `convert(char(64), hashbytes('SHA2_256', ...), 2)` when collision risk matters. Store as `char(32)`/`char(64)` or `varbinary(16)`/`varbinary(32)` — binary is smaller and joins faster; hex is human-readable. Pick one per project and write it into the surrogate-key macro.
- `count(distinct x)` ignores nulls; `count(*)` doesn't — be explicit in tests.

## 6. Performance notes that affect how you write models

- Fabric stores tables as Delta/Parquet with V-Order. There's no clustering key to set; rely on predicates being selective and on limiting columns.
- `select *` in final models is discouraged — every persisted column is a Parquet column forever.
- Wide `varchar(8000)` columns for everything is a common anti-pattern: size strings sensibly (`varchar(100)` names, `varchar(50)` codes) because statistics and memory grants depend on declared width.
- `merge` on very large targets can be slow; keep `unique_key` narrow and filter the source with `is_incremental()` tightly (use a watermark with a small lookback rather than `max(updated_at)` alone).
- Statistics are auto-created; `update statistics` can be run via `run-operation` after big loads.
- Catalog DDL holds locks: many concurrent `create/rename` operations slow everything. Threads 4–8.

## 7. Quick self-check before `dbt run`

```
grep -Ei "limit |nvarchar|::|\"| datetime[ ,)]|ifnull|date_trunc\(|ilike|qualify|with recursive|md5\(|now\(\)" target/compiled/**/*.sql
```
Anything matching needs a second look. Also confirm `order by` only appears with `top`/`offset` or in the outermost select of an analysis.
