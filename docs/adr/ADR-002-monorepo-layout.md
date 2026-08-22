# ADR-002 — Monorepo layout for Fabric Git integration

- **Status:** Accepted
- **Date:** 2026-08-22
- **Deciders:** USER (Kirill Bezzubkin)
- **Supersedes:** the `DBT/` subfolder decision in [ADR-001](ADR-001-dbt-project-in-app-repo.md)

## Context

The repository was initialized on 2026-08-22 with conventions borrowed from the
sibling Power BI repo (`rusloc/ISS_PBI`) and the `dbt-fabric-warehouse` skill. That
initial layout predated `fabric-git-setup-ai-guide.md`, and three parts of it
actively fought Fabric Git integration:

1. **No Fabric Git root.** There was nowhere for a Fabric workspace to connect.
2. **A top-level `notebooks/` folder.** Fabric notebooks are Fabric *items*; a
   parallel tree outside the Fabric root is a second source of truth.
3. **`sql/` documented as holding warehouse DDL.** Canonical DDL belongs to the
   `.Warehouse` database project; `/sql` is explicitly not deployed.

The repository also needs to work as a **template** — a layout that can scaffold a
clean Fabric workspace for a new client, not just this one.

Discovery confirmed the alignment was free: **zero Fabric items and zero dbt
artifacts existed**, so no generated definition and no model history was at risk.

## Decision

Adopt the canonical structure from `fabric-git-setup-ai-guide.md` §2:

```
<repo-root>/                       ← ALSO the dbt project root
├── dbt_project.yml packages.yml selectors.yml
├── models/<domain>/{staging,intermediate,marts/{dimensions,facts}}
├── macros/{generic,business,utilities}
├── tests/{generic,singular}  seeds/  snapshots/  analyses/
├── fabric/workspaces/<key>/       ← Fabric Workspace Git root
├── sql/{investigations,reconciliation,administration,migrations,scratch}
├── scripts/{python,powershell,fabric-api,github}
├── docs/{architecture,domains,runbooks,data-contracts,adr}
├── config/examples/
├── .github/{workflows,CODEOWNERS,pull_request_template.md}
└── .vscode/{extensions.json,settings.shared.json}
```

Four decisions inside that:

**1. The repository root is the dbt project root.** Not `DBT/`. A GitHub-connected
Fabric dbt Job is configured around repository + branch; a subdirectory is not
verified to be supported in this tenant. Root is the safe default (guide §3, §23).

**2. `fabric/workspaces/<key>/` is the Fabric Git root** — two levels, not one. One
Fabric workspace connects to exactly one repo + branch + folder, and it sees only
that folder. The extra `workspaces/` level makes room for a second workspace without
restructuring. The initial key is `data-platform`.

**3. Models are organized domain first, layer second.** Layer-first stops scaling
once a layer holds hundreds of files (guide §8).

**4. Layout authority is the guide; dialect authority is the skill.** Where the
`dbt-fabric-warehouse` skill's scaffold conflicts with the guide's layout — it emits
layer-first plus a `models/utilities/` folder, and uses `int_<entity>_<verb>` — the
guide wins. Where the guide is silent on Fabric T-SQL, the skill wins.

## Alternatives considered

**Keep dbt in `DBT/`.** Rejected. Cleaner repo root, but risks a dbt Job
configuration that cannot find the project. The guide calls root placement
"intentional architecture, not an accidental flat folder layout."

**`fabric/` as a single level, no `workspaces/`.** Rejected. It works for one
workspace and requires moving every item directory to add a second — precisely the
move guide §17 says not to make casually.

**Environment folders (`fabric/dev`, `fabric/prod`).** Rejected outright by guide
§4.3. Promotion is represented by branches, workspaces, and deployment pipelines —
never by copies of the source tree.

## Consequences

- `DBT/` is deleted. `dbt` commands run from the repository root.
- `context/` is deleted; its contents moved to `docs/architecture/` and
  `docs/data-contracts/`.
- ADRs are `docs/adr/ADR-NNN-*.md`, three digits, per guide §31.
- **The `dbt-fabric-warehouse` scaffold cannot be run as-is.** Its output is
  layer-first and would have to be restructured. Scaffolding is now
  scaffold-then-restructure, or a hand-built project following `models/README.md`.
- The `data-platform` key is fixed once a Fabric workspace connects to it. Renaming
  it afterwards breaks the connection (guide §49).
- `CLAUDE.md` and `.claude/` were deliberately left untouched at the USER's
  instruction and now describe the pre-alignment layout. They are stale until
  amended.
- The layout is client-agnostic. Reuse requires changing the dbt project name in
  `dbt_project.yml`, the workspace key, and the identity sections of `README.md`.
