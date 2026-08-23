# APP — ISS-GF Fabric Data Platform

A **monorepo** for a Microsoft Fabric data platform: a dbt project, Fabric workspace
item definitions, developer SQL, automation, and documentation in one repository
with explicit source-of-truth boundaries.

Architecture contract: [`fabric-git-setup-ai-guide.md`](fabric-git-setup-ai-guide.md).
It governs layout and is authoritative over any other document here.

## Two Git mechanisms

The repository feeds Fabric through two independent paths. Confusing them is the
most common way this layout gets broken.

| | **Fabric Workspace Git** | **Fabric dbt Job** |
|---|---|---|
| Consumes | `fabric/workspaces/<key>/` | the dbt project at the **repo root** |
| Direction | two-way sync | one-way pull on job execution |
| Contains | `.Notebook/`, `.DataPipeline/`, `.Warehouse/`, `.SemanticModel/`, `.Report/`, `.DataBuildToolJob/` | `dbt_project.yml`, `models/`, `macros/`, … |

A Fabric workspace connects to **one** repository + branch + Git folder, and sees
only that folder. That is why the Fabric root is `fabric/workspaces/<key>/` and not
the repository root — the root also holds the dbt project, `sql/`, `scripts/` and
`docs/`, none of which Fabric should see.

**A file being in Git does not mean Fabric executes it.** `sql/`, `scripts/` and
`docs/` have no deployment route by design.

## Layout

```
├── dbt_project.yml packages.yml selectors.yml   ← repo root IS the dbt project root
├── models/<domain>/{staging,intermediate,marts/{dimensions,facts}}
├── macros/{generic,business,utilities}
├── tests/{generic,singular}  seeds/  snapshots/  analyses/
│
├── fabric/workspaces/<key>/   ← Fabric Git root — generated, do not reorganize
│
├── sql/{investigations,reconciliation,administration,migrations,scratch}
│                              ← developer SQL, NOT deployed
├── scripts/{python,powershell,fabric-api,github}
│
├── docs/
│   ├── architecture/          ← DESIGN, fabric-workspaces, environment-strategy
│   ├── domains/               ← business meaning per domain
│   ├── data-contracts/        ← source table grain, keys, join paths
│   ├── runbooks/
│   └── adr/                   ← settled decisions
│
├── config/examples/
├── .github/{workflows,CODEOWNERS,pull_request_template.md}
├── .vscode/{extensions.json,settings.shared.json}
│
├── .claude/                   ← AI agents, skills, permissions
├── .log/                      ← session journal (coms/daily/plan/weekly)
└── CLAUDE.md
```

Folders exist only when they have a real use. Add them as work arrives.

## Where does this file go?

| It is… | It goes to |
|---|---|
| a dbt model / macro / test / seed / snapshot | the dbt project at the root |
| a Fabric-generated item definition | `fabric/workspaces/<key>/` |
| canonical warehouse DDL — control tables, procedures, permanent views | the `.Warehouse` database project |
| ad-hoc / reconciliation / admin SQL | `sql/` |
| reusable Python or PowerShell | `scripts/` |
| documentation | `docs/` |
| generated / local / secret | nowhere — `.gitignore` it |

Each folder's `README.md` carries the detail.

## Branches

```
feature/<description> → PR → dev → Fabric DEV → PR → main → TEST/PROD
```

`dev` is what the Fabric DEV workspace and the Fabric dbt Job sync with — load-bearing,
not a style preference. No substantial development on `main`.
`develop` was retired on 2026-08-23 ([ADR-003](docs/adr/ADR-003-branch-strategy.md)).
See [`docs/architecture/environment-strategy.md`](docs/architecture/environment-strategy.md).

## Getting started

**Current state: greenfield.** No Fabric items, no dbt models yet.

1. Fill in [`docs/architecture/fabric-workspaces.md`](docs/architecture/fabric-workspaces.md) —
   workspace GUID, SQL endpoint host, warehouse names, tenant. Everything is blocked on this.
2. Set up dbt locally — [`docs/runbooks/dbt-local-setup.md`](docs/runbooks/dbt-local-setup.md).
3. Connect the Fabric DEV workspace to `/fabric/workspaces/data-platform` on `dev`.
4. Create Fabric items **in Fabric first**, then sync to Git and pull. Do not
   hand-author item definitions.
5. Add a dbt domain — [`models/README.md`](models/README.md).

## Two things to know before writing SQL

- **Fabric Warehouse is not SQL Server.** No `ephemeral`, no `LIMIT`, no `nvarchar`,
  no indexes, no enforced constraints, and a **case-sensitive** collation where
  `'abc' = 'ABC'` is false. Full rules in `.claude/skills/dbt-fabric-warehouse/`.
- **dbt tests are the only integrity layer.** Fabric accepts duplicate keys and
  orphan facts without complaint. Every dim and fact gets `unique` + `not_null`.

## Reusing this as a template

The layout is client-agnostic. To scaffold a new Fabric client:

**Keep as-is:** `fabric/`, the dbt skeleton, `sql/`, `scripts/`, `docs/` structure,
`config/`, `.github/`, `.vscode/`, `.gitignore`, `.gitattributes`, and the guide.

**Change:**
1. `dbt_project.yml` — `name:` and `profile:` (currently `iss_dwh`)
2. `fabric/workspaces/<key>/` — the workspace key, then `fabric/README.md`
3. `docs/architecture/fabric-workspaces.md` — reset every value to `TODO`
4. `.github/CODEOWNERS` — real teams
5. This README and `CLAUDE.md` — client identity
6. Clear `docs/adr/` of client-specific decisions; keep ADR-002 (layout)

**Optional:** `.claude/` (AI agents, skills, permissions) and `.log/` (session
journal) are working conventions, not part of the Fabric contract. Drop them if the
next project does not use them.

## Related repos

| Repo | Path | What |
|---|---|---|
| `rusloc/ISS_PBI` | `d:\__ISS__\__REPORTS` | Power BI report stack — consumes the marts built here |
| `rusloc/EMAILER` | `d:\__ISS__\__EMAILER` | Fabric notebook mailer |
| `rusloc/ISS_DBT` | `d:\__ISS__\__DBT__` | Empty, unused — superseded by [ADR-001](docs/adr/ADR-001-dbt-project-in-app-repo.md) |
