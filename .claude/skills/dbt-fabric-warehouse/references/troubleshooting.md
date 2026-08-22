# Troubleshooting dbt on Fabric Warehouse

Find the error text on the left; apply the fix on the right. When an error isn't here, ask for the **compiled** SQL (`target/compiled/...`) and the full `logs/dbt.log` excerpt, not the model source — most problems are visible only in what the adapter actually sent.

## Connection / auth

| Symptom | Cause | Fix |
|---|---|---|
| `dbt debug` → "Login failed for user '<token-identified principal>'" | Identity not in the workspace, or SP lacks tenant permission | Add user/SP as workspace Admin; enable "Service principals can use Fabric APIs" tenant setting |
| "Cannot open database '<name>' requested by the login" | Warehouse name wrong or case mismatch | `database:` must equal the item name exactly |
| "Login timeout expired" / "TCP Provider: Error code 0x2746" | Capacity paused, firewall blocks 1433, wrong host | Check capacity state; `Test-NetConnection <host> -Port 1433`; confirm host from portal |
| "AADSTS700016 / AADSTS50020" | Wrong tenant | `az login --tenant <id>`; set `tenant_id` explicitly for SP |
| "No module named pyodbc" / "libodbc.so not found" | Old adapter expecting ODBC | `pip install -U dbt-fabric dbt-core` (current versions use mssql-python) |
| Interactive browser prompt appears on every thread | `ActiveDirectoryInteractive` + threads>1 | Switch to `CLI` auth |
| Works in `dbt debug`, fails mid-run with token errors | Long-running job outlives token, or SP secret expired | For SP, check secret expiry; for CLI, `az login` again; keep runs shorter or set `retries: 3` |

## Compilation / SQL dialect

| Symptom | Cause | Fix |
|---|---|---|
| "Incorrect syntax near 'LIMIT'" | ANSI limit | `top (n)` / `offset … fetch` |
| "Incorrect syntax near '::'" | Postgres cast | `cast(x as type)` |
| "Incorrect syntax near 'WITH'… Previous statement must be terminated with a semicolon" | Nested CTE or a CTE inside a subquery, or `with` after a pre-hook | Flatten CTEs; split model; ensure hooks end with `;` |
| "The ORDER BY clause is invalid in views, inline functions, derived tables…" | `order by` in a CTE/view | Remove it or add `top (100) percent`? No — that's ignored; just remove the `order by` |
| "Column, parameter, or variable #n: Cannot find data type nvarchar/datetime" or "data type … is not supported" | Persisting an unsupported type | Cast to `varchar`/`datetime2(6)` in staging |
| "Invalid object name 'stg_…'" | Model built in a different schema than expected (custom schema logic) | Check `generate_schema_name`; run `dbt run -s +model` so upstream exists in the same target |
| "Invalid column name 'X'" on a source | Case-sensitive identifier | Match `identifier:` and column casing exactly as in the warehouse |
| "Attempted to update or delete a row that was updated/deleted multiple times" during merge | Duplicate `unique_key` values in the incremental source | Dedupe in a CTE with `row_number() over (partition by key order by updated_at desc) = 1` |
| "ALTER TABLE … ALTER COLUMN is not supported" | `on_schema_change: sync_all_columns` with a type change | `--full-refresh` the model |
| "CREATE INDEX is not supported" | Copied dbt-sqlserver config/hook | Remove index hooks |
| "Recursive common table expressions are not supported" | `with recursive` | Iterate with a macro loop or use a seeded hierarchy with fixed depth |
| Test `unique` fails on what looks like unique data | Case/whitespace variants under BIN2 collation | Normalize keys in staging (`upper(trim())`) |
| `dbt_utils` macro error "compile failed" / "unknown function" | dbt_utils not supported on tsql | Use `tsql_utils` equivalents or write the macro |
| Ephemeral model errors or "Incorrect syntax" only when referenced | `ephemeral` unsupported | Set `materialized='view'` |

## Runtime / performance

| Symptom | Cause | Fix |
|---|---|---|
| Run hangs at "list_<schema>" / long "Concurrency: N threads" startup | Catalog locks from concurrent DDL; too many schemas | `threads: 4`, `flags: cache_selected_only: true`, `--no-populate-cache`, reduce schema count |
| Intermittent "deadlock victim" on table builds | Two runs (e.g. CI + local) touching same schema | Isolate schemas per developer/CI run; add `concurrency` group in GitHub |
| Merge takes far longer than full refresh | Source not filtered enough; huge key | Tighten `is_incremental()` predicate with lookback; narrow `unique_key`; consider `delete+insert` by date partition |
| Seed fails with "too many parameters (2100)" | Wide seed × 400-row batches | `vars: {max_batch_size: 100}` |
| Snapshot fails "column cannot be NULL" or constraint error | Source has constraints | Snapshot from a staging view |
| Numbers differ between dbt test and Power BI | Power BI semantic model cached / Direct Lake not refreshed | Refresh semantic model; check `dbt_loaded_at` audit column |
| `dbt docs generate` slow | Catalog query across all schemas | Run it only in prod deploy job, not locally |

## Git / CI

| Symptom | Cause | Fix |
|---|---|---|
| Slim CI builds everything | Missing/old prod manifest | Ensure prod job uploads `manifest.json`; download to `--state` path |
| CI can't find `profiles.yml` | Not written in job or wrong `DBT_PROFILES_DIR` | Copy `profiles.yml.example` to `~/.dbt/` in a step; or set `DBT_PROFILES_DIR=.` and commit the env-only example as `profiles.yml` |
| Leftover `ci_<run_id>` schemas pile up | Cleanup step skipped on failure | Make cleanup step `if: always()` and call `drop_ci_schemas` macro |
| Windows devs get CRLF diffs | autocrlf | `.gitattributes` `* text=auto eol=lf` |

## Diagnostic commands

```bash
dbt debug --target <t>
dbt compile -s <model> && cat target/compiled/<project>/models/.../<model>.sql
dbt run -s <model> --debug 2>&1 | grep -A20 "On model"     # shows exact statements sent
dbt ls -s state:modified+ --state prod-artifacts               # what slim CI would build
dbt run-operation fabric_list_schemas                          # macro in assets listing schemas with table counts
```
