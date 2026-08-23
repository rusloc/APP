# `fabric/` — Fabric workspace item definitions

**Everything below `fabric/workspaces/<key>/` is Fabric item-definition territory.**
Fabric generates it. Fabric owns its shape. Treat it as generated source, not as a
folder you organize.

## The boundary

```
fabric/
└── workspaces/
    └── data-platform/     ← ONE Fabric workspace connects here
```

A Fabric workspace is connected to exactly **one** repository + branch + Git folder
combination, and Fabric sees *only* that folder (guide §1.1). This nesting is why
the repository root is not the Fabric Git root: the root also holds the dbt project,
`sql/`, `scripts/`, `docs/` and `.github/`, none of which Fabric should see.

Current workspace keys:

| Key | Fabric workspace | Git folder | Branch | Status |
|---|---|---|---|---|
| `data-platform` | `TODO — set in Fabric` | `/fabric/workspaces/data-platform` | `dev` (DEV) | not yet connected |

The folder name does **not** have to match the Fabric workspace display name — it
has to match what you type into the workspace's Git connection. Pick a stable key
and do not rename it afterwards (guide §49).

Connection details live in [`../docs/architecture/fabric-workspaces.md`](../docs/architecture/fabric-workspaces.md).

## Two Git mechanisms — do not confuse them

| | Fabric Workspace Git | Fabric dbt Job |
|---|---|---|
| Consumes | this folder | the dbt project at the **repo root** |
| Syncs | item definitions both ways | pulls on job execution |
| Contains | `.Notebook/`, `.DataPipeline/`, `.Warehouse/`, `.SemanticModel/`, `.Report/`, `.DataBuildToolJob/` | `dbt_project.yml`, `models/`, `macros/` … |

A Fabric **dbt Job item definition** lives here. The **dbt project source** does not.
They are different artifacts with different owners (guide §23).

## Adding an item — Fabric first

Do not hand-author item definitions. The default procedure (guide §18, §50):

1. Create the item in the Fabric **DEV** workspace.
2. Configure the minimum required settings.
3. Commit/sync Fabric → Git.
4. Pull the branch locally.
5. Inspect the generated directory, then edit supported source files only.

Code-first creation is acceptable *only* when Microsoft documents the format, the
repo already holds a valid example, and logical IDs are handled correctly. If in
doubt, bootstrap from Fabric — a fabricated definition that Fabric rejects costs
more than the round trip.

## Never, without explicit intent and validation

- rename or move an item directory
- flatten an item, or split one item across folders
- rewrite or regenerate `.platform`
- change logical IDs
- invent missing definition files
- bulk-reformat generated JSON / TMDL
- create local "type" folders here that do not mirror real Fabric workspace folders

Renaming a Git directory does **not** rename the Fabric item (guide §19). Deleting
is destructive and gets its own commit after the item is proven obsolete (guide §20).

## Warehouse schema

A `.Warehouse` item is a SQL **database project** (`.sqlproj` + one `.sql` file per
object). That project is the *canonical* source for warehouse tables, views,
procedures and schemas — control tables, stored procedures, permanent utility views.

Do not keep a second copy of that DDL in `sql/`. Do not add a static `CREATE TABLE`
for a relation dbt already builds (guide §15, §51).

## Encoding

`.gitattributes` marks this tree `-text` so Git never rewrites line endings here.
Fabric is sensitive to the exact bytes of its generated files.
