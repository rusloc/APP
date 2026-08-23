# APP — ISS-GF Fabric Data Platform

The dbt project and Fabric workspace item definitions for the ISS-GF data platform
on Microsoft Fabric.

**This repository publishes what Fabric consumes, and nothing else.** The session
journal, runbooks, architecture notes, developer scripts and curriculum that this
work runs on are kept on the developer's machine by design — see
[ADR-004](docs/adr/ADR-004-published-surface.md).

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
the repository root — the root also holds the dbt project, which the workspace must
not try to sync.

**The repository root IS the dbt project root.** That is deliberate: a
GitHub-connected Fabric dbt Job pulls the project from the root. Moving
`dbt_project.yml` into a subfolder breaks the job. See
[ADR-002](docs/adr/ADR-002-monorepo-layout.md).

## Layout

```
├── dbt_project.yml packages.yml selectors.yml   ← repo root IS the dbt project root
├── models/<domain>/{staging,intermediate,marts/{dimensions,facts}}
├── macros/{generic,business,utilities}
├── tests/{generic,singular}  seeds/  snapshots/  analyses/
│
├── fabric/workspaces/<key>/   ← Fabric Git root — generated, do not reorganize
│
├── sql/migrations/            ← landing-zone DDL, run by hand, NOT deployed
└── docs/adr/                  ← settled decisions
```

**A file being in Git does not mean Fabric executes it.** `sql/` has no deployment
route; the migration there is run by hand against the warehouse.

## What is here

- **`models/shop/staging/`** — scenario A1: six staging views, `raw` → `pub`, with
  tests. Executed against the `DWH` warehouse by the Fabric dbt Job.
- **`sql/migrations/001_init_raw_scenarios.sql`** — creates and documents the six
  `raw` landing tables. Deliberately declares **no PK/FK, not even `NOT ENFORCED`**;
  the reason is in the file's section 3 and it matters.
- **`macros/utilities/generate_schema_name.sql`** — with `use_flat_schemas: true`,
  makes `+schema: pub` resolve verbatim, so the dbt Job cannot land models in
  whatever schema its connection happens to default to.

## Branches

```
feature/<description> → PR → dev → Fabric DEV → PR → main → TEST/PROD
```

`dev` is what the Fabric DEV workspace and the Fabric dbt Job sync with —
load-bearing, not a style preference. No substantial development on `main`.
`develop` was retired on 2026-08-23
([ADR-003](docs/adr/ADR-003-branch-strategy.md)).

## Two things to know before writing SQL

- **Fabric Warehouse is not SQL Server.** No `ephemeral`, no `LIMIT`, no `nvarchar`,
  no indexes, no enforced constraints, and a **case-sensitive** collation where
  `'abc' = 'ABC'` is false.
- **dbt tests are the only integrity layer.** Fabric accepts duplicate keys and
  orphan facts without complaint. Every dim and fact gets `unique` + `not_null`.
  `+persist_docs` is banned project-wide — dbt-fabric does not implement
  `alter_relation_comment`, and enabling it is a hard error, not a silent no-op.

## Decisions

| ADR | |
|---|---|
| [ADR-001](docs/adr/ADR-001-dbt-project-in-app-repo.md) | dbt project lives in this repo — partially superseded by ADR-002 |
| [ADR-002](docs/adr/ADR-002-monorepo-layout.md) | monorepo layout; repo root is the dbt project root; domain-first models |
| [ADR-003](docs/adr/ADR-003-branch-strategy.md) | `dev` is the Fabric DEV branch; `develop` retired |
| [ADR-004](docs/adr/ADR-004-published-surface.md) | the remote publishes Fabric-consumable artifacts only |

## Related repos

| Repo | What |
|---|---|
| `rusloc/ISS_PBI` | Power BI report stack — consumes the marts built here |
| `rusloc/EMAILER` | Fabric notebook mailer |
