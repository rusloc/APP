# __PROJECT_NAME__ — dbt Core → Microsoft Fabric Warehouse

## Quick start (Windows / VS Code)
```powershell
python -m venv .venv; .\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
copy .env.example .env            # fill FABRIC_SQL_HOST etc.
copy profiles.yml.example $HOME\.dbt\profiles.yml
az login --tenant <tenant-id>
dbt deps; dbt debug
dbt build -s +dim_customer
pre-commit install
```

## Layout
- `models/staging/<source>/` — `stg_<source>__<entity>` views, 1:1 with raw tables, explicit casts
- `models/intermediate/` — `int_*` business logic, views
- `models/marts/` — `dim_*`, `fct_*` tables / incremental
- `models/utilities/` — date dimension etc.
- `snapshots/` — SCD2 capture; `macros/` — surrogate keys, constraints, ops

## Fabric rules (read before writing SQL)
No `ephemeral`, no `nvarchar`/`datetime`, no `LIMIT`, no nested CTEs, no `dbt_utils` (use `tsql_utils`),
collation is case-sensitive — normalize text keys in staging. Threads stay at 4–8.
