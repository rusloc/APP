# Fabric workspaces, warehouses, and Git connections

> Connection topology for the ISS-GF Fabric data platform.
> **This file is the single source of truth for what connects to what.** Code reads
> `FABRIC_*` env vars and Variable Library entries; humans read this.
> Never put secrets here — GUIDs and hostnames are fine; credentials are not.

## Status

🟡 **Partially filled in** (2026-08-22). The scenario/CI-CD test workspace and its
warehouse exist and are populated. Still missing: workspace GUID, SQL endpoint
host, tenant id, service principal — `dbt debug` cannot connect without them, and
no workspace is Git-connected yet. See `.log/plan/board.md`.

---

## Git connections

One Fabric workspace connects to exactly **one** repository + branch + Git folder
combination, and Fabric sees only that folder (guide §1.1, §4).

| Workspace key | Fabric workspace | Repository | Branch | Git folder | Status |
|---|---|---|---|---|---|
| `data-platform` | `NEW_APP_CI_CD_FLOW_TEST` (DEV) | `rusloc/APP` | `develop` | `/fabric/workspaces/data-platform` | **not connected** |
| `data-platform` | `TODO` (PROD) | `rusloc/APP` | `main` | `/fabric/workspaces/data-platform` | pending [environment-strategy.md](environment-strategy.md) |

The PROD row applies only under Option B (Git-connected PROD). Under Option A —
the recommendation — PROD receives items through a Fabric deployment pipeline and
is **not** Git-connected.

The folder key does not have to match the workspace display name; it has to match
what is typed into the workspace's Git connection. **Once connected, do not rename
it** (guide §49).

Adding a workspace: create `fabric/workspaces/<key>/`, connect Fabric to exactly
that path, bootstrap items in Fabric, sync, pull, and add a row here.

---

## Workspace details

| Field | Value |
|---|---|
| Workspace name (DEV) | `NEW_APP_CI_CD_FLOW_TEST` |
| Workspace GUID (DEV) | `TODO` → `FABRIC_WORKSPACE_ID` |
| Workspace name (PROD) | `TODO` |
| Workspace GUID (PROD) | `TODO` |
| Entra tenant ID | `TODO` → `FABRIC_TENANT_ID` |
| Capacity / SKU | `TODO` |
| Region | `TODO` |
| Workspace admins | `TODO` |

## Warehouses

The dbt target must be a Fabric **Warehouse** item. A Lakehouse SQL analytics
endpoint is read-only — transformations cannot write there.

| Env | Warehouse name | SQL endpoint host | dbt target | Schema strategy |
|---|---|---|---|---|
| dev | **`DWH`** → `FABRIC_WAREHOUSE_DEV` | `TODO` → `FABRIC_SQL_HOST` | `dev` | flat — see below |
| ci | `TODO` | `TODO` | `ci` | `ci_<run_id>_<custom>` |
| prod | `TODO` → `FABRIC_WAREHOUSE_PROD` | `TODO` | `prod` | bare custom schema |

### Schemas in `DWH`

| Schema | Contents | Owner |
|---|---|---|
| `raw` | 6 landing tables, populated from the scenario kit's batch CSVs | `sql/migrations/001_init_raw_scenarios.sql` |
| `pub` | published models — the `shop` domain's target | dbt |

While the scenario kit is running, `use_flat_schemas: true` makes `+schema: pub`
resolve verbatim rather than being prefixed per developer. That is deliberate for
a single-developer flow test; set the var to `false` to restore per-developer
isolation once more than one person builds against `DWH`.

SQL endpoint hosts take the form `<guid>.datawarehouse.fabric.microsoft.com`.

> If dev/ci/prod share one warehouse, say so explicitly here — the schema prefix is
> then the *only* isolation, and a broken PR is one `generate_schema_name` bug away
> from production. A separate dev/CI warehouse is the safer arrangement.

## Authentication

Microsoft Entra ID only. Fabric has no SQL auth and no Windows auth.

| Context | Identity | Mechanism |
|---|---|---|
| Local development | the developer's Entra account | `az login --tenant <tenant-id>`, `authentication: CLI` |
| CI (GitHub Actions) | service principal | `ServicePrincipal`; client id + secret in GitHub Actions secrets |

- **Service principal:** `TODO` — app registration name, client id, secret owner,
  **expiry date**. Secret expiry is a real outage; record it and set a reminder ahead.
- The dbt identity must be a **Workspace Admin**, or hold permission to create
  schemas and tables. Fine-grained `grants` are not supported by the adapter.

## Variable Library

Environment-dependent values consumed by Fabric **items** (notebooks, pipelines,
warehouse bindings) belong in a Fabric Variable Library, not hardcoded into item
definitions that promote to TEST/PROD (guide §26).

| Variable | DEV | PROD | Status |
|---|---|---|---|
| `workspace_id` | `TODO` | `TODO` | not created |
| `warehouse_name` | `TODO` | `TODO` | not created |
| `environment_label` | `dev` | `prod` | not created |

A Variable Library is configuration, not a secret vault.

`.env` / `env_var()` covers the *other* path — local and CI dbt runs. The two are
separate mechanisms for separate consumers; keep them in sync deliberately.

## Source systems

> One row per upstream system. Per-table detail — grain, keys, join paths, quirks —
> goes in [`../data-contracts/`](../data-contracts/).

| System | Type | Lands in warehouse via | Refresh | Owner | Docs |
|---|---|---|---|---|---|
| `TODO` | | | | | `../data-contracts/<schema>.<table>.md` |

## Downstream consumers

| Consumer | Repo | Depends on |
|---|---|---|
| ISS-GF Power BI reports (AVS, COMS) | `rusloc/ISS_PBI` — `d:\__ISS__\__REPORTS` | the `dim_*` / `fct_*` marts in this repo |

Marts are a **contract**. Renaming or re-graining one breaks the semantic models
there — name the affected reports before making the change (guide §56).

> Note: those reports currently source much of their SQL from **PostgreSQL on
> Azure** (see `__REPORTS/context/datasources/sources.md`, including the
> `public.sql_source` table), not from Fabric. The migration path from that
> arrangement to these marts is undecided and is an ADR candidate.

## Related

- [`DESIGN.md`](DESIGN.md) — layer model and target architecture
- [`environment-strategy.md`](environment-strategy.md) — DEV/TEST/PROD lifecycle
- [`../adr/ADR-002-monorepo-layout.md`](../adr/ADR-002-monorepo-layout.md) — repo layout
- `.claude/skills/dbt-fabric-warehouse/references/profiles-and-auth.md` — profiles.yml mechanics
