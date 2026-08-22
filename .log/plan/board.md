# Board — ISS-GF APP

> Standing board. Update in place; do not fork dated copies. Dated day-plans live beside this file as `plan-{yyyy-mm-dd}.md`.

## Blocked — needs the user

| Item | Blocks | Where |
|---|---|---|
| Fabric workspace name + GUID (DEV/PROD) | Git connection, `dbt debug` | `docs/architecture/fabric-workspaces.md` |
| SQL endpoint host | `dbt debug` | same |
| Dev + prod warehouse names | `profiles.yml` targets | same |
| Entra tenant id + service principal | CI auth | same |
| Source system inventory | first staging model | same + `docs/data-contracts/` |
| **Lifecycle choice — Option A or B** | PROD promotion design | `docs/architecture/environment-strategy.md` |
| `.env.example` at repo root | guide §2 artifact | blocked by an overbroad `Read(**/.env*)` deny rule in `.claude/settings.json`; content staged at `config/examples/env.example` |
| Create `develop` branch | Fabric DEV Git binding | git |
| Claude Code restart | `dbt-fabric-warehouse` skill + 3 agents entering the roster | — |
| Microsoft Learn MCP authorization | Fabric doc lookups | claude.ai connector settings |
| North Star goals | plan/daily carry rule | `CLAUDE.md` |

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

1. Fill `docs/architecture/fabric-workspaces.md` (unblocks everything)
2. Choose the lifecycle option and promote it to an ADR
3. Create `develop`; connect Fabric DEV to `/fabric/workspaces/data-platform`
4. Bootstrap the first Fabric item **in Fabric**, sync, pull
5. First dbt domain + first `stg_` model — `models/README.md`
6. CI workflow in `.github/workflows/` (dbt deps → parse → compile)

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
