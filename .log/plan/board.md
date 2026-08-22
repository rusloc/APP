# Board — ISS-GF APP

> Standing board. Update in place; do not fork dated copies. Dated day-plans live beside this file as `plan-{yyyy-mm-dd}.md`.

## Blocked — needs the user

| Item | Blocks | Where |
|---|---|---|
| **Install dbt locally** (`dbt: command not found`) | running A1 at all — it is structurally validated only | `docs/runbooks/dbt-local-setup.md` |
| Fabric workspace **GUID** (DEV) | `dbt debug`, `FABRIC_WORKSPACE_ID` | `docs/architecture/fabric-workspaces.md` |
| SQL endpoint host (`<guid>.datawarehouse.fabric.microsoft.com`) | `dbt debug` | same |
| Entra tenant id + service principal | local auth + CI auth | same |
| **Lifecycle choice — Option A or B** | PROD promotion design | `docs/architecture/environment-strategy.md` |
| `.env.example` at repo root | guide §2 artifact | blocked by an overbroad `Read(**/.env*)` deny rule in `.claude/settings.json`; content staged at `config/examples/env.example` |
| Connect Fabric DEV workspace to Git | committing the dbt Job item definition | Fabric portal |
| Claude Code restart | `dbt-fabric-warehouse` skill + 3 agents entering the roster | — |
| Microsoft Learn MCP authorization | Fabric doc lookups; verifying the dbt Job portal steps | claude.ai connector settings |
| North Star goals | plan/daily carry rule | `CLAUDE.md` |

## Resolved today

- ✅ Workspace name — `NEW_APP_CI_CD_FLOW_TEST`
- ✅ Warehouse name — `DWH`
- ✅ `raw` schema created and populated (6 tables, batch 1)
- ✅ `develop` branch created and pushed
- ✅ Monorepo layout aligned to guide v2 and committed (4 commits, `50e4e46`)
- ✅ Scenario A1 committed on `feature/scenario-a1` (`7d4dcca`)
- ✅ `dbt_scenarios.zip` gitignored; `scenarios.md` tracked as curriculum

## Known drift — CLAUDE.md and .claude/ are stale

Left untouched at USER instruction during the v2 alignment (2026-08-22). They now
describe the pre-alignment layout. Specifically:

1. `CLAUDE.md` structure block lists `DBT/` and `notebooks/` — both gone
2. `CLAUDE.md` says `sql/` holds warehouse DDL — reversed; `/sql` is not deployed
3. `CLAUDE.md` branch rule says "no `develop` until the team is larger than one" — reversed
4. `CLAUDE.md` has no `fabric/` boundary, routing matrix, or item-safety rules
5. `.claude/agents/*` own paths that no longer exist (`notebooks/**`, `DBT/**`)
6. `.claude/settings.json` `Read(**/.env*)` is overbroad — blocks `.env.example`

Fix is item M2–M5, M12 in the alignment change list.

## Next up

1. Install dbt; fill the remaining GUID/host/tenant TODOs; `dbt deps && dbt debug && dbt parse`
2. `dbt build --selector scenario_a1` locally — verify 6 views in `pub`, country_code returns 6 uppercase rows
3. Push A1 on a feature branch → PR → `develop`
4. Create the Fabric dbt Job (repo `rusloc/APP`, branch `develop`, project dir = repo root, `--selector scenario_a1`); correct the portal labels in the runbook afterwards
5. Connect Fabric DEV to `/fabric/workspaces/data-platform`; commit the dbt Job item definition back to Git
6. Load batch 2, re-run — the two `warn` uniqueness tests should fire and the build should still pass
7. Scenario A2 (`dim_product`, table + `NOT ENFORCED` PK post-hook)
8. Choose the lifecycle option and promote it to an ADR
9. CI workflow in `.github/workflows/` (dbt deps → parse → compile)

## Parked

- Realign `CLAUDE.md` + `.claude/agents/*` to the v2 layout
- Extract this repo as a client-agnostic template (see README "Reusing this as a template")
- A `fabric-notebooks` skill, once notebook work is routine
- Archive or repurpose the empty `rusloc/ISS_DBT` repo (ADR-001 consequence)
- `NOT ENFORCED` PK/FK post-hooks once marts exist — Power BI relationship detection needs them
- `package-lock.yml` lands on first `dbt deps`; commit it

## Standing invariants

- One canonical dbt project · one canonical definition per warehouse object · one Git folder per Fabric workspace
- Marts are the **contract** for `rusloc/ISS_PBI`. Renaming or re-graining a `dim_`/`fct_` is a breaking change.
- dbt tests are the only integrity layer Fabric has. No enforced constraints, ever.
- Warehouse collation is case-sensitive. Normalize text keys.
- Never hand-author a Fabric item definition — bootstrap in Fabric, sync, pull.
- A file being in Git does not mean Fabric deploys it.
