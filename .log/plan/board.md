# Board — ISS-GF APP

> Standing board. Update in place; do not fork dated copies. Dated day-plans live beside this file as `plan-{yyyy-mm-dd}.md`.

## Blocked — needs the user

| Item | Blocks | Where |
|---|---|---|
| Fabric workspace name + GUID | everything downstream | `context/datasources/sources.md` |
| SQL endpoint host (`<guid>.datawarehouse.fabric.microsoft.com`) | `dbt debug` | `context/datasources/sources.md` |
| Dev + prod warehouse names | `profiles.yml` targets | `context/datasources/sources.md` |
| Source system inventory | first staging model | `context/datasources/sources.md` |
| Claude Code restart | `dbt-fabric-warehouse` skill + 3 agents entering the roster | — |
| Microsoft Learn MCP authorization | Fabric doc lookups | claude.ai connector settings |
| North Star goals | plan/daily carry rule | `CLAUDE.md` |

## Next up

1. Scaffold `DBT/` via `scaffold_project.py` (gated on warehouse details)
2. Document the first source system in `context/datasources/sql/`
3. First `stg_` model + tests
4. First `dim_` model
5. CI workflow against a dev/CI warehouse (never prod)

## Parked

- A `fabric-notebooks` skill, once notebook work is routine enough to codify
- Archive or repurpose the empty `rusloc/ISS_DBT` repo (ADR-0001 consequence)
- `NOT ENFORCED` PK/FK post-hooks once marts exist — Power BI relationship auto-detect depends on them

## Standing invariants

- Marts here are the **contract** for the Power BI semantic models in `rusloc/ISS_PBI`. Renaming or re-graining a `dim_`/`fct_` is a breaking change — name the affected reports first.
- dbt tests are the only integrity layer Fabric has. No enforced constraints, ever.
- Warehouse collation is case-sensitive. Normalize text keys.
