# Warehouse architecture — ISS-GF APP

> Target-state architecture. Dialect rules and Kimball recipes live in
> `.claude/skills/dbt-fabric-warehouse/references/` — this file covers *shape*.
> Repository layout is governed by `fabric-git-setup-ai-guide.md` at the repo root.

## Current state

**Greenfield.** As of 2026-08-22 the repo holds the monorepo skeleton, conventions,
and docs. There are no Fabric items, no dbt models, and no documented source system.
`fabric/workspaces/data-platform/` is empty and not yet Git-connected.

Everything below describes where this is going.

## Two Git consumption mechanisms

This is the central architectural idea, and the one most often gotten wrong.

```
                         GitHub monorepo (rusloc/APP)
                                    │
              ┌─────────────────────┴─────────────────────┐
              │                                           │
        repo root                              fabric/workspaces/<key>/
        dbt_project.yml, models/                Fabric-generated item dirs
              │                                           │
              │ pulled on job execution                   │ two-way sync
              ▼                                           ▼
     Fabric dbt Job  ──────────────────────────►  Fabric DEV workspace
              │                                           │
              └─────────────────┬─────────────────────────┘
                                ▼
                        Fabric Warehouse
                                │
                                ▼
              Power BI semantic models (rusloc/ISS_PBI)
```

| | **Fabric Workspace Git** | **Fabric dbt Job** |
|---|---|---|
| Consumes | `fabric/workspaces/<key>/` | the dbt project at the **repo root** |
| Direction | two-way sync | one-way pull on execution |
| Trigger | commit/sync in Fabric, or pull from Git | job run |
| Owns | item definitions | transformation source |

A Fabric **dbt Job item definition** is a Fabric artifact and lives under `fabric/`.
The **dbt project source** is not, and lives at the root. They are different
artifacts with different owners — never copy models into `fabric/`.

**A file being in Git does not mean Fabric executes it.** Every permanent artifact
needs an explicit deployment route; `sql/`, `scripts/` and `docs/` have none by design.

## Platform

| Layer | Technology |
|---|---|
| Compute + storage | Microsoft Fabric **Warehouse** item (T-SQL, OneLake-backed) |
| Transformation | dbt Core 1.9.x + `dbt-fabric`, pulled from GitHub by a Fabric dbt Job |
| Ingestion | Fabric notebooks and Data Pipelines, under `fabric/workspaces/<key>/` |
| Orchestration | Fabric Data Pipelines (which can run dbt Job activities); dbt CLI locally |
| Auth | Entra ID only — `az login` for developers, service principal for CI |
| Consumption | Power BI semantic models in `rusloc/ISS_PBI` |

**The target is a Warehouse item, never a Lakehouse SQL analytics endpoint** — the
latter is read-only, so transformations cannot land there.

## Layer model

```
source systems
     │  Fabric notebooks / pipelines — land raw, no business logic
     ▼
  raw tables in the warehouse
     │  declared in models/<domain>/staging/_<domain>__sources.yml
     ▼
  staging          stg_<source>__<entity>          view
     │             1:1 with source · no joins · every column cast
     ▼
  intermediate     int_<domain>__<purpose>         view / table
     │             reusable joins and reshaping
     ▼
  marts            dim_* (dimensions/) · fct_* (facts/)   table / incremental
     │             the consumable star schema
     ▼
  Power BI semantic models
```

Models are organized **domain first, layer second** — `models/<domain>/staging/…`,
not `models/staging/<domain>/…`. Layer-first stops being navigable and stops having
owners once a layer holds hundreds of files.

**Invariants:**
- `source()` only in staging. `ref()` everywhere else.
- Staging never references staging. Marts never reference a source.
- One model, one grain, one responsibility — grain stated in the YAML description.
- Casting happens once, in staging.
- SCD2 on mutating sources is a `snapshot`, not hand-rolled model logic.
- Cross-domain models live in `models/shared/`, never duplicated per domain.

## Why the layers are strict

Fabric gives the warehouse almost no safety rails: no indexes, no IDENTITY, no
enforced primary or foreign keys. Constraints exist only as `NOT ENFORCED` metadata
for the optimizer and for Power BI relationship detection — the database will
happily accept duplicate keys and orphan facts.

That makes **dbt tests the only integrity layer that exists**. Every dim and fact
gets `unique` + `not_null` on its key and `relationships` on its foreign keys.

The other rail is collation: `Latin1_General_100_BIN2_UTF8` is case-sensitive and
binary, so `'abc' = 'ABC'` is false. Text keys are normalized (`upper(trim(...))`)
in staging so downstream joins cannot silently drop rows. Rows lost to case mismatch
produce no error, no warning, and plausible-looking totals — which is why the
normalization is a staging-layer rule, not a per-model judgment call.

## Ownership — one canonical definition each

| Artifact | Canonical location | Reaches Fabric via |
|---|---|---|
| transformation model | `models/<domain>/…` | dbt Job pulls from GitHub |
| warehouse DDL — control tables, procedures, permanent views, schemas | `fabric/workspaces/<key>/<W>.Warehouse/` database project | Workspace Git |
| notebook, pipeline, semantic model, report, dbt Job definition | `fabric/workspaces/<key>/<item>/` | Workspace Git |
| diagnostic / reconciliation / admin SQL | `sql/…` | **not deployed** |
| Python / PowerShell utility | `scripts/…` | not deployed unless invoked |
| documentation | `docs/…` | not deployed |

If the same object is defined twice, one definition is wrong. Never keep two.

## Schema strategy

Environments separate by schema via `macros/generate_schema_name.sql`:

| Target | Schema | Purpose |
|---|---|---|
| `prod` | bare custom schema (`staging`, `marts`, …) | production |
| `dev` | `dev_<username>_<custom>` | per-developer isolation |
| `ci` | `ci_<run_id>_<custom>` | ephemeral per-PR builds |

A separate dev/CI **warehouse** is safer than schema prefixes alone.

## Surrogate keys

MD5 of `concat_ws('|', ...)` over the natural key via the `surrogate_key()` macro —
32-char hex, deterministic across environments and full refreshes. `row_number()`
only where a stable integer is genuinely required. IDENTITY is not an option.

## Materialization defaults

| Layer | Default | Rationale |
|---|---|---|
| staging | `view` | cheap, always fresh, no duplication |
| intermediate | `view` (`table` when reused heavily) | avoid materializing what is read once |
| dims | `table` | small, fully rebuilt |
| large facts | `incremental` (`merge`, `unique_key`) | full refresh on a large fact is a visible outage |
| SCD2 sources | `snapshot` | dbt owns the history |

`ephemeral` is **not available** on Fabric — use `view`.

## Execution

Scheduled runs target a **named selector** from `selectors.yml`, never a
hand-maintained model list — a job listing 200 model names breaks as models are
added, a selector does not.

## Cross-repo contract

The marts here are the interface the Power BI layer builds on. Renaming a
`dim_`/`fct_`, changing its grain, or dropping a column is a **breaking change** to
`rusloc/ISS_PBI`. Name the affected reports before making the change.

## Repository invariants

```
ONE canonical dbt project
ONE canonical definition per Warehouse object
ONE explicit Git folder per Fabric workspace
NO committed credentials
NO generated dbt artifacts in Git
NO duplicate production transformations
NO environment copies of the same source tree
NO arbitrary Fabric metadata rewrites
NO unclear deployment route for permanent artifacts
```

## Open architectural questions

- DEV/TEST/PROD lifecycle — see [`environment-strategy.md`](environment-strategy.md)
- Ingestion pattern per source: pipeline vs notebook vs shortcut/mirroring
- Whether a separate dev/CI warehouse exists
- Incremental strategy and lookback window per fact table
- Where business logic shared with `__REPORTS` lives once marts exist
- Migration path from the reports' current PostgreSQL sources to these marts

Settled decisions: [`../adr/`](../adr/)
