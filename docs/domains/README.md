# `docs/domains/` — business domain documentation

One folder per business domain, mirroring `models/<domain>/`.

```
docs/domains/
└── <domain>/
    └── README.md      ← what the domain covers, KPI definitions, owners, quirks
```

This is the *business* view of a domain: what the entities mean, how the KPIs are
defined, who owns the answers. The *technical* view — grain, keys, join paths of
individual source tables — lives in [`../data-contracts/`](../data-contracts/).

## Status

_(Empty. Domains are created when they have a real use — guide §2. The dbt project
currently has only `models/shared/`.)_

## Suggested shape

```markdown
# <Domain>

- **Owner:**
- **Source systems:**
- **dbt models:** `models/<domain>/`
- **Consumers:** which reports / semantic models depend on this domain's marts

## Entities
## KPI definitions
## Business rules
## Known quirks
```

A measure that contradicts the definition here is wrong, however elegant its SQL.
