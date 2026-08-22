# Warehouse architecture — ISS-GF APP

> Target-state architecture for the ISS-GF Fabric data platform.
> Dialect rules, materialization mechanics, and Kimball recipes live in `.claude/skills/dbt-fabric-warehouse/references/` — this file covers *shape*, not *syntax*.

## Current state

**Greenfield.** As of 2026-08-22 the repo holds conventions, docs, and logs. There is no dbt project, no models, and no documented source system yet. `DBT/` is intentionally empty pending the Fabric connection details in [`context/datasources/sources.md`](../../context/datasources/sources.md).

Everything below describes where this is going, not what exists.

## Platform

| Layer | Technology |
|---|---|
| Compute + storage | Microsoft Fabric **Warehouse** item (T-SQL, OneLake-backed) |
| Transformation | dbt Core 1.9.x + the `dbt-fabric` adapter |
| Ingestion | Fabric notebooks (`notebooks/`) and native Fabric pipelines |
| Orchestration | dbt CLI locally; GitHub Actions in CI |
| Auth | Microsoft Entra ID only — `az login` for developers, service principal for CI |
| Consumption | Power BI semantic models in the sibling repo `rusloc/ISS_PBI` (`d:\__ISS__\__REPORTS`) |

**The target is a Warehouse item, never a Lakehouse SQL analytics endpoint** — the latter is read-only, so transformations cannot land there. This is the single most common Fabric setup mistake.

## Layer model

```
source systems
     │  (Fabric notebooks / pipelines — land raw, no business logic)
     ▼
  raw tables in the warehouse
     │  declared in _<source>__sources.yml
     ▼
  staging          stg_<source>__<entity>          view
     │             1:1 with source · no joins · every column explicitly cast
     ▼
  intermediate     int_<entity>_<verb>             view / table
     │             reusable joins and reshaping · not consumed directly
     ▼
  marts            dim_* · fct_* · agg_*           table / incremental
     │             the consumable star schema
     ▼
  Power BI semantic models (rusloc/ISS_PBI)
```

**Invariants:**
- `source()` appears **only** in staging. `ref()` everywhere else.
- Staging never references staging. Marts never reference a source.
- One model, one grain, one responsibility — the grain is stated in the model's YAML `description`. If it takes two sentences, it is two models.
- Casting happens once, in staging. Downstream layers inherit stable types.
- SCD2 on mutating sources is a `snapshot` (`snap_<source>__<entity>`), not hand-rolled model logic.

## Why the layers are strict

Fabric gives the warehouse almost no safety rails: no indexes, no IDENTITY, no enforced primary or foreign keys. Constraints exist only as `NOT ENFORCED` metadata for the query optimizer and for Power BI relationship detection — the database will happily accept duplicate keys and orphan facts.

That makes **dbt tests the only integrity layer that exists**. Every dim and fact gets `unique` + `not_null` on its key and `relationships` on its foreign keys. A model without key tests is not finished, it is merely written.

The other rail is the collation: `Latin1_General_100_BIN2_UTF8` is case-sensitive and binary, so `'abc' = 'ABC'` is false. Text keys are normalized (`upper(trim(...))`) in staging so downstream joins cannot silently drop rows. Rows lost to case mismatch produce no error, no warning, and plausible-looking totals — which is why the normalization is a staging-layer rule rather than a per-model judgment call.

## Schema strategy

Environments share a warehouse and separate by schema, via `macros/generate_schema_name.sql`:

| Target | Resulting schema | Purpose |
|---|---|---|
| `prod` | the bare custom schema (`staging`, `marts`, …) | production |
| `dev` | `dev_<username>_<custom>` | per-developer isolation |
| `ci` | `ci_<run_id>_<custom>` | ephemeral per-PR builds |

A broken PR cannot clobber a production table, and two developers cannot collide. CI should run against a **separate dev/CI warehouse** where one is available; the schema prefix is the fallback, not the ideal.

## Surrogate keys

MD5 of `concat_ws('|', ...)` over the natural key, via the `surrogate_key()` macro — 32-char hex, deterministic, reproducible across environments and full refreshes. `row_number()` only where a stable integer is genuinely required. IDENTITY is not an option on Fabric.

## Materialization defaults

| Layer | Default | Rationale |
|---|---|---|
| staging | `view` | cheap, always fresh, no storage duplication |
| intermediate | `view` (`table` when reused heavily) | avoid materializing what is read once |
| dims | `table` | small, fully rebuilt, no incremental complexity |
| large facts | `incremental` (`merge` strategy, `unique_key`) | full refresh on a large fact is a visible outage — Fabric has no zero-downtime swap |
| SCD2 sources | `snapshot` | dbt owns the history |

`ephemeral` is **not available** on Fabric — use `view`.

## Cross-repo contract

The marts in this repo are the interface the Power BI layer builds on. Renaming a `dim_`/`fct_` model, changing its grain, or dropping a column is a **breaking change** to `rusloc/ISS_PBI`. Name the affected reports before making the change, not after.

Correspondingly, business definitions (KPI logic, fiscal calendar, naming) that both repos depend on should have exactly one home. `__REPORTS/context/business-logic.md` currently holds them; when a definition moves upstream into a dbt model, the doc moves with it.

## Open architectural questions

Tracked as ADR candidates, not yet decided:

- Ingestion pattern per source — Fabric pipeline vs. notebook vs. shortcut/mirroring.
- Whether a separate dev/CI **warehouse** exists, or schema prefixes are the only isolation.
- Incremental strategy and lookback window per fact table.
- Where business logic shared with `__REPORTS` lives once marts exist.

See [`decisions/`](decisions/) for what has been settled.
