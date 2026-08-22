# ADR-001 — The dbt project lives in the `__APP__` repo

- **Status:** Accepted — **partially superseded by [ADR-002](ADR-002-monorepo-layout.md)**
- **Date:** 2026-08-22
- **Deciders:** USER (Kirill Bezzubkin)

> **What survives:** the dbt project lives in this repository (`rusloc/APP`), not in
> the separate `rusloc/ISS_DBT` repo. The monorepo reasoning below still holds.
>
> **What is reversed:** this ADR placed the project in a `DBT/` subfolder. ADR-002
> moves it to the **repository root**, so a GitHub-connected Fabric dbt Job can pull
> it directly. Read every "`DBT/`" below as "repository root".

## Context

Two candidate homes for the ISS-GF dbt project existed at the same time:

1. `d:\__ISS__\__APP__\DBT\` — an empty folder inside this repo (`rusloc/APP`), which is being set up to hold Fabric artifacts generally: notebooks, T-SQL sources, and dbt models.
2. `d:\__ISS__\__DBT__\` — a separate git repo (`rusloc/ISS_DBT`), created 2026-08-20, containing a single commit and nothing but a 10-byte `README.md`.

Neither had any content, so the choice was still free. Leaving both in place would have guaranteed the question resurfacing later with real code on one side of it.

The wider workbench at `d:\__ISS__\` is organised as one repo per subdomain of the ISS-GF client engagement — `__REPORTS` (Power BI), `__EMAILER` (notebook mailer), `__APP__` (Fabric data platform). The question was whether dbt is a subdomain of `__APP__` or a subdomain of its own.

## Decision

**The dbt project lives at `__APP__/DBT/`.** The `rusloc/ISS_DBT` repo is not used.

## Rationale

- **dbt is not independent of the rest of the platform.** Its sources are landed by the notebooks in `notebooks/`, its grain and join-path knowledge lives in `context/datasources/sql/`, and its layer model is documented in `docs/architecture/DESIGN.md`. Splitting the project from that context means either duplicating it or reaching across repos for it — both worse than a folder boundary.
- **One repo, one log history.** The `.log/` ritual (coms, daily, plan) covers a working session, and sessions routinely touch a source doc, a notebook, and a model together. Two repos would fracture the record of a single day's work.
- **A change usually spans layers.** Adding a source means a schema doc, an ingestion step, a `sources.yml` entry, and a staging model. In one repo that is one commit and one reviewable diff; across two it is a coordination problem with no tooling to enforce it.
- **The team is one person.** The usual argument for splitting — independent ownership, independent release cadence, independent CI — does not apply yet.
- A folder boundary is cheap to promote to a repo boundary later. The reverse merge is harder, and the history is worse.

## Alternatives considered

**Keep dbt in `rusloc/ISS_DBT`.** Rejected. It buys a cleaner CI trigger surface (any push runs dbt CI) at the cost of splitting dbt from the context and documentation it depends on. Path filters in GitHub Actions solve the CI concern without the split.

**Scaffold into `__APP__/DBT/` now, extract to `__DBT__` later once it stabilises.** Considered and set aside as an unnecessary hedge — it defers a decision that is cheap to revisit anyway, and an explicitly provisional layout tends to attract provisional conventions.

## Consequences

- `DBT/` is the dbt project root. `dbt` commands run from there, or with `--project-dir DBT`.
- `.gitignore` scopes dbt artifacts to that folder (`DBT/target/`, `DBT/dbt_packages/`, `DBT/logs/`) as well as at the root, so a stray run from either location stays ignored.
- CI will need a path filter or a `working-directory: DBT` step rather than assuming the repo root is the project root.
- **`rusloc/ISS_DBT` is now redundant.** It is left untouched by this decision; archiving, deleting, or repurposing it is a separate call for the USER. Until then it is a trap for anyone who finds it and assumes it is live — its README should eventually point here.
- If dbt later needs independent CI, ownership, or release cadence, extracting `DBT/` into its own repo with `git subtree split` preserves the history. Revisit then, not before.
