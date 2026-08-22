---
name: dbt-fabric-warehouse
description: Fine-grained dbt Core skill for building a data warehouse in Microsoft Fabric Warehouse using the dbt-fabric adapter, developed locally in VS Code and versioned in GitHub. Use this skill for ANY dbt work that targets Fabric — writing or reviewing models (staging, intermediate, marts, dims/facts), sources.yml/schema.yml, tests, snapshots, seeds, macros, incremental/merge logic, dbt_project.yml, profiles.yml and Entra ID auth, VS Code setup, sqlfluff, pre-commit, GitHub Actions CI/CD, or debugging dbt errors against Fabric. Trigger whenever the user mentions dbt together with Fabric, "Fabric Warehouse", "Synapse Data Warehouse in Fabric", dbt-fabric, OneLake DWH, or Kimball/star-schema modelling in dbt — even if they just say "write me a dbt model" and Fabric is the known target. Do NOT use for dbt Cloud/dbt platform, Fabric Lakehouse/Spark (dbt-fabricspark), or generic SQL Server.
---

# dbt Core → Microsoft Fabric Warehouse

This skill captures how to develop a dbt Core project on a local PC (VS Code), commit it to GitHub, and deploy it to a Microsoft Fabric Warehouse using the official `dbt-fabric` adapter. Fabric Warehouse speaks T-SQL but is *not* SQL Server: many SQL Server features are missing or behave differently, and the adapter has its own materialization rules. Most dbt-on-Fabric failures come from ignoring those differences, so the guidance below is opinionated on purpose.

## First: decide what kind of request this is

| Request type | What to do |
|---|---|
| New project / "set me up" | Run `scripts/scaffold_project.py` or copy `assets/`, then walk through `references/vscode-and-local-setup.md` and `references/profiles-and-auth.md` |
| Write / review a model | Read `references/fabric-tsql-rules.md` (non-negotiable dialect rules) and `references/project-conventions.md` (layering + naming) before writing SQL |
| Incremental, merge, snapshot, seed, clone | Read `references/materializations.md` |
| Facts, dims, SCD2, surrogate keys, star schema | Read `references/dwh-patterns.md` |
| GitHub Actions / CI / deploy to prod | Read `references/ci-cd-github.md`, use `assets/.github/workflows/dbt-ci.yml` |
| "dbt run failed with…" | Jump to `references/troubleshooting.md` |

Load only the reference files the task needs; they are written to be read independently.

## Environment assumptions (confirm if the user contradicts them)

- **dbt Core** (not dbt Cloud, not dbt Fusion unless the user says so), latest 1.x, in a Python virtual environment.
- Adapter **`dbt-fabric`** installed with `pip install -U dbt-fabric`. Recent versions bundle their own driver via `mssql-python`; installing an ODBC driver is **no longer required** (older docs still say otherwise — don't send the user to download ODBC 18 unless they are pinned to an old adapter version).
- Target is a **Fabric Warehouse** item (not the read-only SQL analytics endpoint of a Lakehouse — transformations cannot write there).
- Auth is **Microsoft Entra ID** only: Azure CLI (`az login`) for developers, a **service principal** for CI. SQL auth and Windows auth do not exist on Fabric.
- The identity used by dbt must be a **Workspace Admin** (or at minimum have the warehouse permissions to create schemas/tables); fine-grained grants via dbt's `grants` config are not supported.
- Code lives in **GitHub**; `profiles.yml` and secrets never do.

## Non-negotiable rules when writing model SQL for Fabric

Full detail and rationale in `references/fabric-tsql-rules.md`. The short list that must be in your head every time:

1. **No `ephemeral` materialization.** Use `view` for thin intermediate logic instead. The adapter can't reliably inline CTEs into T-SQL.
2. **Flat, sequential CTEs only.** Never nest a `WITH` inside a CTE or subquery. A chain `with a as (...), b as (select .. from a)` is fine.
3. **No `LIMIT`**, use `TOP (n)` — and no `ORDER BY` in views or non-final CTEs unless paired with `TOP`/`OFFSET`.
4. **Data types:** use `varchar(n)` not `nvarchar`, `datetime2(6)` not `datetime`, `bit`, `bigint`, `decimal(p,s)`, `float`, `date`, `time(6)`, `varbinary`, `uniqueidentifier`. Never persist `nvarchar`, `nchar`, `datetime`, `smalldatetime`, `money`, `text/ntext/image`, `xml`, `geography`, `sql_variant`. Max string length is `varchar(8000)`; `varchar(max)` is allowed but capped at 16 MB.
5. **Collation is `Latin1_General_100_BIN2_UTF8` (case-sensitive, binary).** Normalize keys with `upper(trim(...))` or `lower(trim(...))` before comparing/joining text. `'abc' = 'ABC'` is **false**.
6. **No IDENTITY reliance, no indexes, no enforced constraints.** Generate surrogate keys with the `surrogate_key()` macro in `assets/macros/` (MD5 of `concat_ws('|', ...)`, 32-char hex) or `tsql_utils.surrogate_key`; `row_number()` only when a stable integer is required. Primary/foreign/unique keys exist only as `NOT ENFORCED` metadata; dbt tests are the actual integrity layer, so every dim/fact gets `unique` + `not_null` tests on its key.
7. **Quoting:** identifiers with `[brackets]`; string literals with single quotes; escape `'` as `''`. Keep object names lower_snake_case so brackets are rarely needed.
8. **Packages:** `dbt-utils` is not supported. Use `tsql-utils` (`dbt-msft/tsql-utils`) and `dbt_date`-free logic. Check any community package for `dbt_utils` dependency before adding it.
9. **`{{ this }}` and `is_incremental()`** work as usual; the default incremental strategy is `merge` and requires a `unique_key`.
10. **Temp tables** (`#name`) are session-scoped and supported but dbt models should not create them — express the logic as CTEs or separate models.

## Model-writing procedure (follow every time)

1. **Locate the layer** — staging (`stg_`), intermediate (`int_`), or marts (`dim_`/`fct_`/`agg_`). Naming and folder rules are in `references/project-conventions.md`.
2. **Check the source contract** — every raw table must appear in a `_<source>__sources.yml` with `database:`, `schema:`, `loaded_at_field` and freshness where meaningful. `source()` never appears outside staging.
3. **Write the SQL** as: `config()` block → `with` chain of flat CTEs → `final` CTE → `select * from final`. One model, one grain, one responsibility. Explicitly cast every column in staging models so downstream types are stable.
4. **Pick materialization** — `view` for staging, `view`/`table` for intermediate, `table` for dims, `incremental` (merge) for large facts, `snapshot` for SCD2 sources. Justify anything else. Details in `references/materializations.md`.
5. **Write the YAML** alongside: description on the model and on every column, `unique`/`not_null` on keys, `relationships` on FKs, `accepted_values` on low-cardinality flags. Use `contract: {enforced: true}` on mart models once column types are stable.
6. **Compile, then run narrowly:** `dbt compile -s <model>` → inspect `target/compiled/...sql` for Fabric-illegal syntax → `dbt run -s <model>` → `dbt test -s <model>`. Never suggest a full `dbt run` to validate one model.
7. **Commit** on a feature branch with a conventional message (`feat(marts): add fct_orders`), open a PR; CI runs `dbt build` against a dev/CI warehouse.

## Commands you will use constantly

```bash
dbt debug                              # validate profile + connection (run after any profiles.yml change)
dbt deps                               # install packages.yml
dbt compile -s stg_sales__orders       # check generated T-SQL before touching the warehouse
dbt run   -s +fct_orders               # model and its upstream
dbt build -s state:modified+ --defer --state prod-artifacts/   # CI-style slim build
dbt test  -s tag:critical
dbt source freshness
dbt snapshot
dbt docs generate && dbt docs serve
dbt run-operation <macro> --args '{...}'
```

Use `--threads 4` (or set `threads: 4` in the profile) — Fabric's catalog locks make high thread counts *slower*, not faster. Set `flags: {cache_selected_only: true}` in `dbt_project.yml` for the same reason.

## Project layout this skill produces

```
repo/
├── .github/workflows/dbt-ci.yml      # lint + slim build on PR, full build on main
├── .vscode/settings.json             # interpreter, sqlfluff, file associations
├── .sqlfluff  .sqlfluffignore        # tsql dialect, templater=dbt
├── .pre-commit-config.yaml
├── .gitignore                        # target/, dbt_packages/, logs/, .env, profiles.yml
├── requirements.txt                  # dbt-fabric, sqlfluff, sqlfluff-templater-dbt, pre-commit
├── dbt_project.yml
├── packages.yml                      # tsql-utils
├── profiles.yml.example              # template only; real file lives in ~/.dbt/ or is env-driven
├── models/
│   ├── staging/<source_system>/      # stg_<source>__<entity>.sql + _<source>__sources.yml + _<source>__models.yml
│   ├── intermediate/<domain>/        # int_<entity>_<verb>.sql
│   └── marts/<domain>/               # dim_*.sql, fct_*.sql, _<domain>__models.yml
├── snapshots/
├── seeds/
├── macros/
├── tests/                            # singular tests
└── analyses/
```

Templates for every file above are in `assets/`. `scripts/scaffold_project.py <name>` copies them and substitutes the project name.

## Style reconciliation

If the user has a house SQL formatting skill (e.g. `sql-style-formatter`), apply it — **but** Fabric dialect rules in this skill win over any style rule that would produce invalid T-SQL (e.g. a style that prefers `LIMIT`, double-quoted identifiers, or `::` casts). Always use `cast(x as type)`, never `::`.

## Things to proactively tell the user

- When they ask for `ephemeral`, `nvarchar`, `datetime`, `LIMIT`, `dbt_utils`, `grants`, indexes, or `IDENTITY` — explain the Fabric constraint and provide the substitute, don't silently comply.
- When they plan a full-refresh of a large fact table — Fabric has no zero-downtime swap for `table` materialization beyond the adapter's rename dance; suggest `incremental` with periodic `--full-refresh` in a maintenance window, or `table_clone` for a safety copy first.
- When CI uses the same warehouse as prod — recommend a separate dev/CI warehouse (or at least a separate schema prefix via `generate_schema_name`) so a broken PR can't clobber production tables.
- When they expect Power BI relationships to "just work" — they need `NOT ENFORCED` PK/FK constraints created post-hook (pattern in `references/dwh-patterns.md`) plus the semantic model; dbt tests don't create constraints.

## Reference index

- `references/fabric-tsql-rules.md` — dialect rules, data types, collation, functions that differ, what's unsupported
- `references/project-conventions.md` — folder layout, naming, YAML standards, tagging, `generate_schema_name`
- `references/materializations.md` — view/table/incremental (merge, append, delete+insert, microbatch)/snapshot/seed/table_clone specifics on dbt-fabric
- `references/dwh-patterns.md` — Kimball on Fabric: surrogate keys, SCD2, date dim, fact patterns, NOT ENFORCED constraints for Power BI
- `references/profiles-and-auth.md` — profiles.yml for CLI/service principal/env, env_var pattern, multiple targets
- `references/vscode-and-local-setup.md` — venv, extensions, settings, sqlfluff, pre-commit, daily dev loop
- `references/ci-cd-github.md` — branch strategy, GitHub Actions with slim CI and prod deploy, secrets, artifacts
- `references/troubleshooting.md` — error message → cause → fix
