# Runbook — run this dbt project from a Fabric dbt Job

End-to-end flow: **local VS Code → GitHub → Fabric dbt Job → `DWH`**.

| | |
|---|---|
| Workspace | `NEW_APP_CI_CD_FLOW_TEST` |
| Warehouse | `DWH` |
| Source schema | `raw` |
| Target schema | `pub` |
| Repository | `rusloc/APP` |
| Branch | `develop` |
| dbt project dir | **repository root** |

> ⚠️ The Fabric portal steps below are described from the guide and Microsoft's
> published behaviour, not from a verified run — the Microsoft Learn connector is
> unauthenticated in this session, so exact field labels may differ. The *shape*
> (repo + branch + command) is right; confirm the labels against
> https://learn.microsoft.com/en-us/fabric/data-factory/dbt-job-configure
> and correct this file after the first successful run.

---

## 1. Validate locally first

Never debug a Fabric job for a problem you could have caught on your laptop.

```bash
az login --tenant <tenant-id>
dbt deps
dbt debug                       # connection to DWH
dbt parse                       # project resolves
dbt build --selector scenario_a1
```

Then the scenario's own validation:

```sql
select country_code, count(*) from pub.stg_shop__customers group by country_code;
-- 6 rows, all uppercase.  9 rows or any lowercase = normalisation is missing.
```

Expected on batch 1: 6 views in `pub`, all tests pass. On batch 2 the two
`severity: warn` uniqueness tests fire — that is the duplicate delta arriving,
not a failure.

## 2. Push

```bash
git checkout -b feature/scenario-a1
git add -A
git commit -m "feat(shop): scenario A1 staging views raw -> pub"
git push -u origin feature/scenario-a1
# open a PR into develop, merge
```

The dbt Job pulls from a **branch**, so nothing reaches it until the merge lands.
That is the point of the flow test.

## 3. Create the dbt Job in Fabric

In `NEW_APP_CI_CD_FLOW_TEST` → **New item** → **dbt Job**.

Configure:

| Setting | Value |
|---|---|
| Source | GitHub |
| Repository | `rusloc/APP` |
| Branch | `develop` |
| dbt project directory | repository root (`/` or blank) |
| Target warehouse | `DWH` |
| Command | `dbt build --selector scenario_a1` |

**Why the project directory is the root** — a GitHub-connected dbt Job is
configured around repository + branch. Keeping `dbt_project.yml` at the root
means there is no subdirectory setting to get wrong. This is the reason ADR-002
moved the project out of `DBT/`.

**Use the selector, not a model list.** `--selector scenario_a1` keeps working as
models are added; `--select stg_shop__customers stg_shop__orders …` does not.

**Authentication.** The job runs as its own identity — confirm it has permission
to create views and tables in `DWH`. It must be a Workspace Admin, or hold
warehouse permissions to create schemas and objects; `grants` are not supported
by the adapter.

**Schema.** The job supplies its own connection, and its default schema may not
be `pub`. That does not matter here: `+schema: pub` plus
`macros/utilities/generate_schema_name.sql` (with `use_flat_schemas: true`)
resolves to `pub` verbatim. If models appear in some other schema, that macro or
that var is the first place to look.

## 4. Run and verify

```sql
-- objects created
select s.name, o.name, o.type_desc
from sys.objects o join sys.schemas s on s.schema_id = o.schema_id
where s.name = 'pub'
order by o.name;
-- expect 6 views: stg_shop__customers, __events, __fx_rates,
--                 __order_lines, __orders, __products

select count(*) from pub.stg_shop__customers;   -- 40
select count(*) from pub.stg_shop__orders;      -- 152 after batch 1
```

## 5. Commit the job item back to Git

The dbt Job **item definition** is a Fabric artifact and is Git-syncable. Once it
exists and runs, commit it from Fabric so it lands at:

```
fabric/workspaces/data-platform/<Job name>.DataBuildToolJob/
```

Two different artifacts, do not confuse them:

- **dbt project source** → repository root. Pulled by the job on execution.
- **dbt Job definition** → `fabric/workspaces/<key>/`. Synced by Workspace Git.

Never copy models into the job item's folder.

**Prerequisite:** the workspace must first be Git-connected to
`/fabric/workspaces/data-platform` on `develop` — see
[`../architecture/fabric-workspaces.md`](../architecture/fabric-workspaces.md).
That connection does not exist yet.

## 6. Batch 2

Reload `raw` with the `batch_2/` CSVs (truncate first for `customers` and
`products`; the other four depend on which scenario you are running — see
`scenarios.md` §0), then re-run the job. Nothing in the dbt project changes.

## Troubleshooting

| Symptom | Cause |
|---|---|
| `dbt debug` passes, `dbt run` cannot create objects | Target is a Lakehouse SQL analytics endpoint (read-only), not a Warehouse item |
| Models land in the wrong schema | `use_flat_schemas` var, or `generate_schema_name.sql` |
| Job cannot find `dbt_project.yml` | Project directory is not the repository root |
| Permission denied creating views | Job identity is not a Workspace Admin |
| Job runs old code | It pulled a branch that has not received the merge |
| Uniqueness tests warn after batch 2 | Expected — the duplicate `order_id=1157` and the 20 re-sent events |

Error → cause → fix for dbt/Fabric errors generally:
`.claude/skills/dbt-fabric-warehouse/references/troubleshooting.md`
