# Environment strategy — DEV / TEST / PROD

> Guide §34 requires choosing **one** lifecycle deliberately and documenting it.
> 🔴 **This decision is not yet made.** The recommendation below is a proposal, not
> a record. Promote it to an ADR once confirmed.

## Branch strategy (decided)

```
feature/<short-description>
      ↓  Pull Request
     dev            ← Fabric DEV workspace + Fabric dbt Job sync here
      ↓  Pull Request / release
    main            ← promotion source
```

No substantial development happens directly on `main` (guide §33).

The branch is **`dev`**, not `develop` — see
[`../adr/ADR-003-branch-strategy.md`](../adr/ADR-003-branch-strategy.md). `develop`
was retired on 2026-08-23; it was a strict ancestor of `dev`, so nothing was lost.
The guide's examples still say `develop`; read that as the generic placeholder it is.

Branch names: `feature/add-shipment-commission`, `fix/invoice-allocation`,
`chore/upgrade-dbt-package`.

## Promotion — two options

### Option A — Git-connected DEV, deployment pipelines to TEST/PROD *(recommended)*

```
dev → Fabric DEV (Git-connected) → validation → Fabric Deployment Pipeline → TEST → PROD
```

Git is source control and developer collaboration. The deployment pipeline is
controlled promotion. Each tool does what it is for (guide §55).

Why this one: promotion becomes an explicit, auditable action with deployment rules
for environment-specific bindings, rather than a branch merge implicitly mutating a
production workspace. It is also Microsoft's general CI/CD direction.

Cost: a second mechanism to learn and configure.

### Option B — Git-connected DEV and PROD

```
dev  → Fabric DEV      (Git folder /fabric/workspaces/<key>)
main → Fabric PROD     (Git folder /fabric/workspaces/<key>)
```

Simpler — one mechanism, and PROD state is always visible in Git.

Cost: merging to `main` becomes a production deployment. Environment-specific
bindings must be handled by Variable Libraries rather than deployment rules, and a
bad merge reaches PROD with no gate between.

## What is NOT an option

Do not create `fabric/dev/`, `fabric/test/`, `fabric/prod/` or `models-dev/` — three
copies of one logical source (guide §4.3). Environment difference is expressed by:

- Git branches
- separate Fabric workspaces
- deployment pipelines and deployment rules
- **Fabric Variable Libraries** for workspace ids, warehouse names, endpoints,
  environment labels (guide §26)
- dbt targets in `profiles.yml`

## dbt environment separation

dbt separates by target and schema, independently of the Fabric item lifecycle:

| Target | Schema | Purpose |
|---|---|---|
| `dev` | `dev_<username>_<custom>` | per-developer isolation in a shared warehouse |
| `ci` | `ci_<run_id>_<custom>` | ephemeral per-PR builds |
| `prod` | bare custom schema | production |

A separate dev/CI **warehouse** is safer than schema prefixes alone — with one
warehouse, a `generate_schema_name` bug is all that stands between a PR and a
production table.

## Configuration values, not secrets

A Variable Library is configuration, not a secret vault (guide §26). Credentials go
to Entra, Fabric connections, or GitHub Actions secrets — never to Git, and never
into a Variable Library.

## Open

- [ ] Choose Option A or B and record it as an ADR
- [ ] Confirm whether a separate dev/CI warehouse exists
- [ ] Decide which values become Variable Library entries
