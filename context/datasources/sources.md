# Data sources — ISS-GF APP

> Inventory of the Fabric workspace, its warehouses, and the systems feeding them.
> **This file is the single source of truth for connection topology.** Code reads `FABRIC_*` env vars; humans read this.
> Never put secrets here — no passwords, no client secrets, no tokens. GUIDs and hostnames are fine; credentials are not.

## Status

🔴 **Not yet filled in.** Every `TODO` below blocks dbt scaffolding — `profiles.yml` cannot be written and `dbt debug` cannot be run without them. See `.log/plan/board.md`.

## Fabric workspace

| Field | Value |
|---|---|
| Workspace name | `TODO` |
| Workspace GUID | `TODO` → env var `FABRIC_WORKSPACE_ID` |
| Entra tenant ID | `TODO` |
| Capacity / SKU | `TODO` |
| Region | `TODO` |
| Workspace admins | `TODO` |

## Warehouses

The dbt target must be a Fabric **Warehouse** item. A Lakehouse SQL analytics endpoint is read-only — transformations cannot write there.

| Env | Warehouse name | SQL endpoint host | dbt target | Schema strategy |
|---|---|---|---|---|
| dev | `TODO` → `FABRIC_WAREHOUSE_DEV` | `TODO` → `FABRIC_SQL_HOST` | `dev` | `dev_<username>_<custom>` |
| ci | `TODO` | `TODO` | `ci` | `ci_<run_id>_<custom>` |
| prod | `TODO` | `TODO` | `prod` | bare custom schema |

SQL endpoint hosts take the form `<guid>.datawarehouse.fabric.microsoft.com`.

> If dev/ci/prod share a single warehouse, say so explicitly here — the schema prefix is then the *only* isolation, and a broken PR is one `generate_schema_name` bug away from production. A separate dev/CI warehouse is the safer arrangement.

## Authentication

Microsoft Entra ID only. Fabric has no SQL auth and no Windows auth.

| Context | Identity | Mechanism |
|---|---|---|
| Local development | the developer's own Entra account | `az login --tenant <tenant-id>`, then `authentication: CLI` in `profiles.yml` |
| CI (GitHub Actions) | service principal | `ServicePrincipal` auth; client id + secret in GitHub Actions secrets, never in the repo |

- **Service principal:** `TODO` — app registration name, client id, secret owner, expiry date.
- The identity dbt runs as must be a **Workspace Admin** (or hold warehouse permissions to create schemas and tables). Fine-grained `grants` are not supported by the adapter.
- Secret expiry is a real outage risk. Record the expiry date above and put a reminder ahead of it.

## Source systems

> One row per upstream system. Per-table detail — grain, keys, join paths, quirks — goes in [`sql/`](sql/), one file per schema/table.

| System | Type | Lands in warehouse via | Refresh | Owner | Docs |
|---|---|---|---|---|---|
| `TODO` | | | | | `sql/<schema>.<table>.md` |

## Downstream consumers

| Consumer | Repo | Depends on |
|---|---|---|
| ISS-GF Power BI reports (AVS, COMS) | `rusloc/ISS_PBI` — `d:\__ISS__\__REPORTS` | the `dim_*` / `fct_*` marts in this repo |

Marts are a **contract**. Renaming or re-graining one breaks the semantic models over there — name the affected reports before making the change.

> Note: the reports currently source much of their SQL from **PostgreSQL on Azure** (see `__REPORTS/context/datasources/sources.md`, including the `public.sql_source` table), not from Fabric. The migration path from that arrangement to these marts is not yet decided and is an ADR candidate.

## Related

- Layer model and target architecture → [`../../docs/architecture/DESIGN.md`](../../docs/architecture/DESIGN.md)
- Where dbt lives and why → [`../../docs/architecture/decisions/ADR-0001-dbt-project-in-app-repo.md`](../../docs/architecture/decisions/ADR-0001-dbt-project-in-app-repo.md)
- `profiles.yml` and auth mechanics → `.claude/skills/dbt-fabric-warehouse/references/profiles-and-auth.md`
