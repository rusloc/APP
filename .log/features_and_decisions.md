# Features & Decisions — ISS-GF APP

> Human-readable `idea → decisions → features` read-through of the ADR ledger (`docs/architecture/decisions/`).
> Holds future plans on top of the historical record. Updated in lockstep with `.log/daily/`.

---

## Decisions

### 2026-08-22 — Monorepo realigned to fabric-git-setup guide v2
Adopted the guide's canonical structure. The four load-bearing parts: the repository root **is** the dbt project root (so a GitHub-connected Fabric dbt Job can pull it); `fabric/workspaces/<key>/` is the Fabric Git root, two levels deep; models are organized **domain first, layer second**; and where the guide and the `dbt-fabric-warehouse` skill disagree, **the guide governs layout and the skill governs Fabric T-SQL dialect**.
→ **ADR-002** · reverses the `DBT/` half of ADR-001

### 2026-08-22 — Workspace key is `data-platform`
The guide's own canonical example (§4.1, §49). Free to change until a Fabric workspace connects to `/fabric/workspaces/data-platform`; fixed afterwards, because renaming breaks the connection.

### 2026-08-22 — The skill's dbt scaffold cannot be run as-is
`scaffold_project.py` emits layer-first models, a `models/utilities/` folder, flat `macros/`/`tests/`, `int_<entity>_<verb>` naming, and no `selectors.yml` — seven conflicts with guide §2/§8/§9/§10/§13. Scaffolding is now scaffold-then-restructure, or hand-built per `models/README.md`.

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

- **A `fabric-notebooks` skill** — codify the notebook lane once its work is routine enough to have a repeatable shape. Currently the agent definition carries the conventions inline.
- **Archive `rusloc/ISS_DBT`** — ADR-0001 makes it redundant. Left alone for now; the user decides whether to archive, delete, or repurpose it.
- **`NOT ENFORCED` PK/FK post-hooks on marts** — Power BI relationship auto-detect depends on them (pattern in the skill's `references/dwh-patterns.md`). Not actionable until marts exist.

---

## Features

| Feature | State | Notes |
|---|---|---|
| Repo initialization (CLAUDE.md, agents, logs, docs, gitignore) | `implemented` | 2026-08-22 |
| dbt project scaffold | `planned` | blocked on Fabric connection details |
| First source system documented in `context/datasources/sql/` | `planned` | grain must be verified by profiling query, not assumed |
| First `stg_` model | `planned` | after scaffold |
| First `dim_` model | `planned` | after staging |
| GitHub Actions CI (slim build vs dev/CI warehouse) | `planned` | template exists in the skill's `assets/.github/workflows/` |
| North Star goals locked | `planned` | placeholder block in CLAUDE.md |
