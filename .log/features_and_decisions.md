# Features & Decisions — ISS-GF APP

> Human-readable `idea → decisions → features` read-through of the ADR ledger (`docs/adr/`).
> Holds future plans on top of the historical record. Updated in lockstep with `.log/daily/`.

---

## Decisions

### 2026-08-23 — `+persist_docs` is banned project-wide on Fabric
dbt-fabric implements neither `alter_relation_comment` nor `alter_column_comment`. Enabling `persist_docs` is **not** a silent no-op — every model carrying a description hard-errors *after* its relation is created, taking all downstream tests to `SKIP`. Descriptions live in YAML and `dbt docs`, not in the warehouse catalogue. The reason is recorded inline in `dbt_project.yml` so it is not re-added from memory.
→ consequence: the skill's scaffold at `.claude/skills/dbt-fabric-warehouse/assets/dbt_project.yml:31` still ships this line and infects every project generated from it.

### 2026-08-23 — `tsql_utils` pinned to an exact version, not a range
`1.2.0`, not `[">=1.2.0", "<2.0.0"]`. The original range `[">=0.11.0", "<1.0.0"]` matched **no published version** — dbt Hub goes 0.9.0 → 0.10.0 → 1.0.0. With no `package-lock.yml` in the repo, a range is not reproducible anyway, so an exact pin says what actually runs.

### 2026-08-23 — Fabric↔GitHub documentation scoped to the two connections
The runbooks cover the workspace Git connection and the dbt Job's repo connection, with PAT and permissions spelled out. GitHub Actions CI and PROD promotion were deliberately excluded rather than half-written.

### 2026-08-23 — Verified and secondary-sourced facts are marked apart
Workspace-side Git steps are cited to Microsoft Learn. The dbt Job's source-control fields are marked secondary-sourced with a scoped "confirm on first run" marker, because Microsoft documents the adapter/profile surface and publishes nothing about the Git fields. The blanket "unverified" banner was removed only where the facts were actually verified.

### 2026-08-23 — `dev` is the branch the Fabric DEV workspace uses; `develop` retired
The rename started as a side-effect of debugging error `20407` (a `/` in the branch name was one of two suspects). The download problem was elsewhere, but by then the dbt Job was configured against `dev` and the flow test had closed against it. USER confirmed `dev` is the DEV branch. `develop` (`50e4e46`) is a **strict ancestor** of `dev` (`7d4dcca`), so it is deleted rather than merged — nothing is lost. The vendored guide is deliberately **not** edited; its `develop` is a generic placeholder this repo instantiates as `dev`.
→ **ADR-003** · amends the branch strategy in `environment-strategy.md` · six documents updated

### 2026-08-22 — Monorepo realigned to fabric-git-setup guide v2
Adopted the guide's canonical structure. The four load-bearing parts: the repository root **is** the dbt project root (so a GitHub-connected Fabric dbt Job can pull it); `fabric/workspaces/<key>/` is the Fabric Git root, two levels deep; models are organized **domain first, layer second**; and where the guide and the `dbt-fabric-warehouse` skill disagree, **the guide governs layout and the skill governs Fabric T-SQL dialect**.
→ **ADR-002** · reverses the `DBT/` half of ADR-001

### 2026-08-22 — Workspace key is `data-platform`
The guide's own canonical example (§4.1, §49). Free to change until a Fabric workspace connects to `/fabric/workspaces/data-platform`; fixed afterwards, because renaming breaks the connection.

### 2026-08-22 — The skill's dbt scaffold cannot be run as-is
`scaffold_project.py` emits layer-first models, a `models/utilities/` folder, flat `macros/`/`tests/`, `int_<entity>_<verb>` naming, and no `selectors.yml` — seven conflicts with guide §2/§8/§9/§10/§13. Scaffolding is now scaffold-then-restructure, or hand-built per `models/README.md`.

### 2026-08-22 — No PK/FK on the raw landing tables, not even `NOT ENFORCED`
Verified against the data, not assumed: `raw.orders` contains a duplicate `order_id=1157` in batch 2, and 20 of 61 batch-2 events re-use batch-1 ids. Fabric's optimizer **trusts** `NOT ENFORCED` constraints and can simplify joins on the strength of them, so declaring one the data violates can produce silently wrong query results — worse than no constraint. Keys belong on the modelled dim/fact tables, added in a `post_hook` *after* dbt tests have proven uniqueness.
→ `sql/migrations/001_init_raw_scenarios.sql` section 3

### 2026-08-22 — Staging uniqueness tests on `orders` and `events` are `severity: warn`
Staging is 1:1 with the extract, so it carries the deliberate duplicates. Those tests exist to report that the delta arrived, not to break the build. They become error-severity on the deduplicated `fct_orders` in scenario A3. Prove uniqueness, then enforce it — the same ordering as the constraint decision above.

### 2026-08-22 — The `shop` domain publishes everything to one schema, `pub`
Layer separation is by model prefix (`stg_`/`int_`/`dim_`/`fct_`), not by schema. `macros/utilities/generate_schema_name.sql` with `use_flat_schemas: true` makes `+schema: pub` resolve verbatim, so the Fabric dbt Job cannot land models elsewhere depending on what schema its own connection defaults to.

### 2026-08-22 — DEV/TEST/PROD lifecycle left open, deliberately
Guide §34 requires choosing one lifecycle and documenting it. Both options are written up in `docs/architecture/environment-strategy.md` with a recommendation (Git-connected DEV + deployment pipelines to TEST/PROD), but the choice is the USER's and is recorded as pending rather than assumed.

### 2026-08-22 — dbt project lives in `__APP__/DBT/`
**Partially reversed same day by ADR-002** — the monorepo conclusion stands; the `DBT/` subfolder does not.
Not in the sibling `rusloc/ISS_DBT` repo (which exists but holds only a README). One repo per workspace subdomain; dbt, notebooks, and raw SQL share the same context, docs, and log history.
→ **ADR-0001** · consequence: `rusloc/ISS_DBT` is now redundant and should be archived or repurposed.

### 2026-08-22 — No dbt scaffolding until Fabric connection details are known
`DBT/` holds only a README with the exact scaffold command. Scaffolding before the workspace GUID, SQL host, and warehouse names exist would produce a project that cannot be validated with `dbt debug` — a scaffold nobody can run is a scaffold nobody trusts.
→ gated on `context/datasources/sources.md`

### 2026-08-22 — Log naming uses hyphens here, spaces in `__REPORTS`
`coms-2026-08-22.md` vs `coms 2026-08-22.md`. Deliberate divergence: hyphens avoid quoting every path in git, globs, and PowerShell. Documented in both repos' CLAUDE.md so neither gets "fixed" to match the other.

### 2026-08-22 — 3-agent roster
`dbt-modeler`, `fabric-sql`, `fabric-notebooks`. Kimball / star-schema design is a **checklist inside `dbt-modeler`** (backed by the skill's `references/dwh-patterns.md`), not a fourth agent — per the roster-discipline rule that cross-cutting concerns live inside the owning agent.

### 2026-08-22 — Fabric dialect knowledge lives in the skill, not CLAUDE.md
CLAUDE.md references `.claude/skills/dbt-fabric-warehouse/` rather than restating its 10 dialect rules. A second copy of a rule set drifts, and then the two contradict each other with equal authority.

### 2026-08-22 — Marts are a cross-repo contract
The `dim_`/`fct_` models here are consumed by the Power BI semantic models in `rusloc/ISS_PBI`. Renaming or re-graining one is a breaking change; the affected reports get named before the change is made.

---

## Ideas (parked)

- **Anti-pattern due for promotion — *config that has never been executed once*.** Two sightings on 2026-08-23: a dependency range matching no published version, and an adapter-unsupported feature enabled project-wide. Both read as authoritative, both were wrong, neither is detectable without running. Promotion rule met → `docs/architecture/anti-patterns.md`.
- **Anti-pattern candidate, one sighting — cross-workspace binding baked into a promoted item definition.** The dbt Job item is reported to carry its warehouse target as `workspaceId` + `artifactId` in `dbt-content.json`; harmless with one workspace, wrong the moment a second syncs the same folder. Reported fix is an all-zeros `workspaceId` meaning "current workspace". Confirm when the item definition is first committed.
- **Fix `+persist_docs` in the skill's scaffold** — `assets/dbt_project.yml:31`. Load-bearing for the client-template goal.
- **Correct `scenarios.md` B4** — it predicts descriptions are "silently not persisted"; reality is a hard error. Belongs in Part C (expected-failure drills), and its answer is now known.
- **A `fabric-notebooks` skill** — codify the notebook lane once its work is routine enough to have a repeatable shape. Currently the agent definition carries the conventions inline.
- **Archive `rusloc/ISS_DBT`** — ADR-0001 makes it redundant. Left alone for now; the user decides whether to archive, delete, or repurpose it.
- **`NOT ENFORCED` PK/FK post-hooks on marts** — Power BI relationship auto-detect depends on them (pattern in the skill's `references/dwh-patterns.md`). Not actionable until marts exist.

---

## Features

| Feature | State | Notes |
|---|---|---|
| Repo initialization (CLAUDE.md, agents, logs, docs, gitignore) | `implemented` | 2026-08-22 |
| Monorepo layout aligned to fabric-git-setup guide v2 | `implemented` | 2026-08-22, ADR-002; committed in 4 commits, `develop` created |
| Raw landing zone DDL — 6 tables in `raw` | `implemented` | 2026-08-22; USER ran it against `DWH` |
| Scenario A1 — 6 staging views + tests, `raw` → `pub` | `implemented` | 2026-08-23 **executed against `DWH`** — 6 views created in `pub` via the Fabric dbt Job |
| Fabric dbt Job ↔ GitHub connection | `implemented` | 2026-08-23; repo `rusloc/APP`, dbt project at repository root |
| End-to-end flow test `local → GitHub → Fabric dbt Job → DWH` | `implemented` | 2026-08-23; the loop ADR-002 laid the repo out to prove |
| Fabric↔GitHub setup runbooks (PAT + permissions) | `implemented` | 2026-08-23; `docs/runbooks/fabric-git-integration.md` + rewritten `fabric-dbt-job.md` |
| Scenario A2 — `dim_product`, table + `NOT ENFORCED` PK post-hook | `planned` | first scenario that materialises a table |
| Scenarios A3–A15 (incremental, snapshots, seeds, clone) | `planned` | Part A is **not** complete — only A1 exists |
| Batch 2 reload + re-run | `planned` | the two `warn` uniqueness tests should fire; build should still pass |
| Fabric DEV **workspace** Git connection | `implemented` | 2026-08-23 — but connected to **`develop`**, not `dev`; must be switched per ADR-003 |
| dbt Job item definition committed to Git | `implemented` | `55c0bc2` on `develop` — "Committing 3 items from workspace d97a25d9-…"; contents not yet inspected |
| Merge `develop` → `dev`, switch the Fabric branch, retire `develop` | `planned` | ordered migration; deleting `develop` first destroys the item definitions |
| First source system documented in `docs/data-contracts/` | `planned` | grain must be verified by profiling query, not assumed |
| GitHub Actions CI (`dbt deps` → `parse` → `compile`) | `planned` | template in the skill's `assets/.github/workflows/` |
| Client-agnostic template extraction | `planned` | README has the keep/change list |
| `CLAUDE.md` + `.claude/agents/*` realigned to v2 layout | `planned` | 6 known drifts on the board |
| North Star goals locked | `planned` | placeholder block in CLAUDE.md |
