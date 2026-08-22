# `sql/` — developer SQL, **not deployed**

Nothing in this folder is deployed by Fabric or executed automatically. A file
being committed to Git does not mean Fabric runs it (guide §7).

If a `.sql` file defines an object that Fabric is supposed to own and deploy, it
does **not** belong here.

## Layout (guide §29)

| Folder | Contents |
|---|---|
| `investigations/` | troubleshooting and analytical queries; sub-folder per domain |
| `reconciliation/` | repeatable cross-system checks (source vs warehouse totals) |
| `administration/` | operational / admin / capacity queries |
| `migrations/` | temporary migration aids |
| `scratch/` | short-lived local exploration |

## Where SQL actually belongs

Classify before saving. Never dump `.sql` into a generic folder (guide §52).

| It is… | It goes to |
|---|---|
| a dbt `select` transformation | `models/<domain>/...` |
| canonical warehouse DDL — control tables, procedures, permanent views, schemas | the `.Warehouse` database project under `fabric/workspaces/<ws>/` |
| a diagnostic / one-off query | `sql/investigations/` |
| a repeatable cross-system check | `sql/reconciliation/` |
| an admin or capacity query | `sql/administration/` |
| a temporary migration aid | `sql/migrations/` |

**One canonical definition per warehouse object** (guide §59). If the same
`CREATE VIEW` exists here and in the Warehouse database project, one of them is
wrong — and the wrong one is usually this one.

## Fabric dialect

These queries run against a Fabric Warehouse: `TOP (n)` not `LIMIT`, `varchar` not
`nvarchar`, `datetime2(6)` not `datetime`, `cast(x as t)` not `::`, and collation
`Latin1_General_100_BIN2_UTF8` — case-sensitive, so `'abc' = 'ABC'` is false.

Full rules: [`../.claude/skills/dbt-fabric-warehouse/references/fabric-tsql-rules.md`](../.claude/skills/dbt-fabric-warehouse/references/fabric-tsql-rules.md)

## Hygiene

- No credentials, connection strings, or tenant IDs in a committed query.
- No query results, extracts, or data dumps (guide §28).
- `scratch/` is for throwaway work — do not let it become an undocumented library.
