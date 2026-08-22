# APP — ISS-GF Fabric Data Platform

Microsoft Fabric artifacts for the **ISS-GF** client: dbt models, T-SQL sources, and Fabric notebooks. Weight is on **dbt and SQL**.

This repo is one subdomain of the ISS-GF client workbench at `d:\__ISS__\`. Its sibling `__REPORTS` (`rusloc/ISS_PBI`) holds the Power BI report stack that consumes the marts built here.

## Layout

```
DBT/                → the dbt project (not yet scaffolded — see DBT/README.md)
notebooks/          → Fabric notebooks (.ipynb): ingestion, one-off analysis
sql/                → non-dbt T-SQL: warehouse DDL, source views, exploration
context/
  datasources/
    sources.md      → Fabric workspace, warehouses, source systems, auth
    sql/            → one doc per source table: grain, keys, join paths, quirks
docs/
  architecture/
    DESIGN.md       → layer model and target architecture
    decisions/      → ADRs
    anti-patterns.md
.log/               → coms / daily / plan / weekly
.claude/
  skills/           → dbt-fabric-warehouse
  agents/           → dbt-modeler · fabric-sql · fabric-notebooks
CLAUDE.md           → AI coding instructions (read this first)
```

`notebooks/` and `sql/` are created when the first artifact lands in them.

## Stack

dbt Core 1.9.x + the **`dbt-fabric`** adapter → a Fabric **Warehouse** item (not a Lakehouse SQL endpoint — that one is read-only). Auth is Microsoft Entra ID only: `az login` for developers, a service principal for CI.

## Getting started

**Current state: greenfield.** The dbt project has not been scaffolded yet — it is gated on the Fabric connection details.

1. Fill in the workspace, warehouse, and auth details in [`context/datasources/sources.md`](context/datasources/sources.md). Everything is blocked on this.
2. Scaffold the dbt project — see [`DBT/README.md`](DBT/README.md) for the command and prerequisites.
3. `az login --tenant <tenant-id>`, then `dbt debug` from `DBT/` to confirm the connection.

## Working in this repo

Read [`CLAUDE.md`](CLAUDE.md) first — it carries the conventions, the layer model, the logging routine, and the rules that are not negotiable.

Two that matter before you touch anything:

- **Fabric Warehouse is not SQL Server.** No `ephemeral`, no `LIMIT`, no `nvarchar`, no indexes, no enforced constraints, and a **case-sensitive** collation where `'abc' = 'ABC'` is false. The full rule set lives in the `dbt-fabric-warehouse` skill under `.claude/skills/`.
- **dbt tests are the only integrity layer.** Fabric will accept duplicate keys and orphan facts without complaint. Every dim and fact gets `unique` + `not_null` on its key.

## Related repos

| Repo | Path | What |
|---|---|---|
| `rusloc/ISS_PBI` | `d:\__ISS__\__REPORTS` | Power BI report stack (PBIP/TMDL) — consumes the marts built here |
| `rusloc/EMAILER` | `d:\__ISS__\__EMAILER` | Fabric notebook mailer |
| `rusloc/ISS_DBT` | `d:\__ISS__\__DBT__` | Empty, unused — superseded by [ADR-0001](docs/architecture/decisions/ADR-0001-dbt-project-in-app-repo.md) |
