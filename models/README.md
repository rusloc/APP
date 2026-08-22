# `models/` — dbt models, domain first

## Layout

**Domain first, layer second** (guide §8). Not layer-first.

```
models/
├── shared/                  ← cross-domain models; the only domain that exists yet
│   ├── staging/
│   ├── intermediate/
│   └── marts/
│       ├── dimensions/
│       └── facts/
└── <domain>/                ← add per guide §48
    ├── README.md
    ├── staging/
    ├── intermediate/
    └── marts/{dimensions,facts}/
```

A layer-first project with 200 files per layer stops being navigable and stops
having owners. Domain-first scales; it is the reason for the repeated layer blocks
in `dbt_project.yml`.

> **This differs from the `dbt-fabric-warehouse` skill**, whose scaffold emits
> layer-first (`models/staging/<source>/`) plus a `models/utilities/` folder.
> **The guide wins on layout; the skill wins on Fabric T-SQL dialect.** Utility
> models such as a date dimension go in `models/shared/marts/dimensions/`.

## Naming (guide §10)

| Layer | Pattern | Example |
|---|---|---|
| staging | `stg_<source_system>__<entity>` | `stg_erp__orders` |
| intermediate | `int_<domain>__<purpose>` | `int_sales__shipment_invoice` |
| dimension | `dim_<entity>` | `dim_customer` |
| fact | `fct_<business_process>` | `fct_shipments` |

Note the **double underscore** in staging and intermediate. Model names are
dependencies and public contracts — do not rename in bulk without a migration plan.

## Layer rules

- `source()` appears **only** in staging. `ref()` everywhere else (guide §11).
- Staging is 1:1 with a source table: no joins, every column explicitly cast.
- Staging never references staging. Marts never reference a source.
- **One model, one grain, one responsibility.** State the grain in the YAML
  description. If it takes two sentences, it is two models.
- Never hardcode `schema.table` for a relation this project owns.

## YAML

Keep YAML next to the models it describes — never one repository-wide `schema.yml`
(guide §9).

```
models/sales/staging/_sales__sources.yml
models/sales/staging/_sales__models.yml
models/sales/marts/_sales__marts.yml
```

dbt tests are the **only** integrity layer Fabric has: no indexes, no IDENTITY, no
enforced constraints. Every dim and fact gets `unique` + `not_null` on its key and
`relationships` on its foreign keys. A model without key tests is written, not done.

## Tags

Set `cadence:` and `tier:` per model; `domain:` and `layer:` come from
`dbt_project.yml`. `selectors.yml` depends on these — keep them in sync.

```yaml
models:
  - name: fct_shipments
    config:
      tags: ["cadence:daily", "tier:core"]
```

## Adding a domain (guide §48)

1. Pick the domain name.
2. `mkdir -p models/<domain>/{staging,intermediate,marts/{dimensions,facts}}`
3. Copy the `shared:` block in `dbt_project.yml`, rename it, update `+tags`.
4. Add `models/<domain>/README.md`.
5. Declare sources in `models/<domain>/staging/_<domain>__sources.yml`.
6. Add a selector in `selectors.yml` **only if** something will schedule it.
7. Add a `CODEOWNERS` line if the team has owners.
8. `dbt parse && dbt compile`.

Do not duplicate a model across domains — if two domains need it, it belongs in
`shared/`.

## Writing SQL

Fabric Warehouse is **not** SQL Server. Read
[`../.claude/skills/dbt-fabric-warehouse/references/fabric-tsql-rules.md`](../.claude/skills/dbt-fabric-warehouse/references/fabric-tsql-rules.md)
before writing a model. The rules that bite most often: no `ephemeral`, flat CTEs
only, `TOP (n)` not `LIMIT`, `varchar`/`datetime2(6)` only, and a **case-sensitive**
collation where `'abc' = 'ABC'` is false — normalize text keys or lose rows silently.
