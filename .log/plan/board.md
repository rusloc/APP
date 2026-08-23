# Board — ISS-GF APP

> Standing board. Update in place; do not fork dated copies. Dated day-plans live beside this file as `plan-{yyyy-mm-dd}.md`.

## Blocked — needs the user

| Item | Blocks | Where |
|---|---|---|
| **Install dbt locally** — local Python is **3.10**; `dbt-fabric` needs `>=3.11,<3.14`. Needs Python 3.12 + Azure CLI | local `dbt debug` / `compile` / `run`. A1 now runs *in Fabric*, so this no longer blocks the scenario kit | `docs/runbooks/dbt-local-setup.md` (its install line is wrong for this machine) |
| `CLAUDE.md` / `.claude/` — ignore-only, or actually untrack? | 47 files leaving the repo, incl. the whole skill | `.gitignore` (rule added 2026-08-23; both still tracked) |
| Fabric workspace **GUID** (DEV) — candidate `d97a25d9-c310-4386-9052-327f5ca1018d` found in Fabric's commit message; **confirm against the portal URL** | `dbt debug`, `FABRIC_WORKSPACE_ID` | `docs/architecture/fabric-workspaces.md` |
| **Merge `develop` → `dev`, then switch the Fabric workspace's Git branch, then delete `develop`** — in that order | 3 Fabric item definitions exist only on `develop` | [ADR-003](../../docs/adr/ADR-003-branch-strategy.md) |
| SQL endpoint host (`<guid>.datawarehouse.fabric.microsoft.com`) | `dbt debug` | same |
| Entra tenant id + service principal | local auth + CI auth | same |
| **Lifecycle choice — Option A or B** | PROD promotion design | `docs/architecture/environment-strategy.md` |
| `.env.example` at repo root | guide §2 artifact | blocked by an overbroad `Read(**/.env*)` deny rule in `.claude/settings.json`; content staged at `config/examples/env.example` |
| Connect Fabric DEV workspace to Git | committing the dbt Job item definition | Fabric portal |
| Microsoft Learn MCP authorization | Fabric doc lookups; verifying the dbt Job portal steps | claude.ai connector settings |
| North Star goals | plan/daily carry rule | `CLAUDE.md` |

## Resolved — 2026-08-23

- ✅ **The flow test closed** — `local → GitHub → Fabric dbt Job → DWH`; six `stg_shop__*` views created in `pub`
- ✅ Fabric dbt Job connected to GitHub (`rusloc/APP`, project dir = repository root)
- ✅ Scenario **A1** executed for real against `DWH` — no longer "structurally validated only"
- ✅ `20407` GitHub download failure — resolved on the connection side
- ✅ `20450` `dbt deps` exit 2 — `packages.yml` pinned a **non-existent** `tsql_utils` 0.11.x; pinned `1.2.0`
- ✅ `alter_relation_comment` failure — `+persist_docs` removed from `dbt_project.yml`
- ✅ Fabric↔GitHub runbooks written; PAT and permissions documented for the first time
- ✅ Branch renamed `feature/scenario-a1` → `dev`; old branch deleted locally and remotely
- ✅ Microsoft Learn MCP blocker worked around — docs reached directly over the web
- ✅ `weekly-2026-W34.md` written (first weekly rollup)
- ✅ **ADR-003** — `dev` is the Fabric DEV branch; `develop` retired. Six documents amended
- ✅ **Claude Code restart done** — `dbt-fabric-warehouse` skill and all three agents (`dbt-modeler`, `fabric-sql`, `fabric-notebooks`) are in the loaded roster; open since 2026-08-22
- ✅ **2026-08-22 closed retroactively** — daily flipped to `DAY CLOSED` with a verification addendum; `plan-2026-08-23.md` reconstructed to close the file-per-day gap

## Resolved — 2026-08-22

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

1. **Delete `develop` on the remote** (ADR-003 decided it; the branch still exists). Review `chore/monorepo-alignment` for deletion at the same time. Fix `CLAUDE.md:187`, which still says "no `develop` until the team is larger than one" — now wrong twice over.
2. Connect Fabric DEV to `/fabric/workspaces/data-platform` on **`dev`** (mechanism 1 — still unmade). Follow `docs/runbooks/fabric-git-integration.md`; it has never been walked.
3. Commit the dbt Job item definition back to Git; inspect `dbt-content.json` for the reported `workspaceId`/`artifactId` warehouse binding — confirms or kills that anti-pattern candidate.
4. Correct the runbooks with what the first real run answered: PAT type and scopes that worked, whether the advanced-selector field honoured `--selector scenario_a1`, the real source-control field labels, whether one PAT served both connections.
5. Write the anti-pattern entry — *config never executed once, presented as authoritative*. Two sightings; promotion rule met.
6. Fix `+persist_docs` in the skill's scaffold (`assets/dbt_project.yml:31`) and correct `scenarios.md` B4 (hard error, not silent; belongs in Part C).
7. Load batch 2, re-run — the two `warn` uniqueness tests should fire and the build should still pass.
8. Scenario A2 (`dim_product`, table + `NOT ENFORCED` PK post-hook) — first table materialization, first `models/shop/marts/`.
9. Python 3.12 + Azure CLI; pin `dbt-core~=1.11.0` / `dbt-fabric~=1.10.0` to mirror the runtime; fix `dbt-local-setup.md`.
10. Clear the two dbt 1.11 deprecations in `_shop__models.yml` (7 + 2 occurrences) — errors under dbt 2.0.
11. Choose the lifecycle option and promote it to an ADR.
12. CI workflow in `.github/workflows/` (dbt deps → parse → compile).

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
