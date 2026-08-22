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

This is **mechanism 2** of the two in
[`../architecture/DESIGN.md`](../architecture/DESIGN.md): the dbt Job pulls the
dbt project from the repository root, one-way, when it runs. It is independent
of the workspace Git connection, which syncs *item definitions* and is covered
in [`fabric-git-integration.md`](fabric-git-integration.md). Two mechanisms, two
authorisations, two failure modes.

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

## 3. Prerequisites

| Requirement | Where |
|---|---|
| **dbt jobs (preview)** tenant switch enabled | Admin portal → Tenant settings |
| **Contributor** role or higher on the workspace | to create and manage the job |
| **Read/write** on `DWH` | to create objects |
| Build + read/write on linked connections | to bind the warehouse connection |

The runtime is fixed by Fabric, not by you:

| | |
|---|---|
| dbt job runtime | V1.0 (the only version) |
| dbt Core | 1.11 |
| `dbt-fabric` adapter | 1.10.0 |
| Python | 3.12 |

`require-dbt-version: [">=1.9.0", "<2.0.0"]` in `dbt_project.yml` is satisfied by
1.11. `packages.yml` pins only `dbt-msft/tsql_utils` — confirm it resolves inside
the runtime on the first run, because there is **no build caching**: every run
compiles the project fresh from source and no artifacts survive between runs.

That last limitation has a consequence worth stating once: `state:modified+` and
`--defer` cannot work from a Fabric dbt Job, since there is no prior manifest to
compare against. Slim/state-based CI belongs in GitHub Actions, not here.

## 4. Create the dbt Job

In `NEW_APP_CI_CD_FLOW_TEST` → **+ New item** → search for and select **dbt job**
→ enter a name, select a location, **Create**.

The landing page offers three ways to start a project: practise with a sample
project, bring project files in directly, or connect to a repository. Take the
repository option — see §5.

### Profile — `dbt configurations`

Open **dbt configurations** and set:

| Field | Value |
|---|---|
| Adapter | `DataWarehouse` (the Fabric default) |
| Connection name | the connection to `DWH` |
| **Schema** (required) | `pub` |
| Seed data | off — this project has no seeds yet |

**Apply.**

**Identity.** The Fabric Data Warehouse adapter authenticates with **Microsoft
Entra (OAuth)** — that is the only supported method for this adapter, so there is
no client secret to manage on the job side. The identity it runs as needs
permission to create views and tables in `DWH`; make it a Workspace Admin, or
grant warehouse permissions to create schemas and objects. Fine-grained `grants`
are not supported by the adapter.

**Schema.** The job supplies its own connection and its own default schema. That
is harmless here: `+schema: pub` plus
`macros/utilities/generate_schema_name.sql` (with `use_flat_schemas: true`)
resolves to `pub` verbatim. If models appear in some other schema, that macro or
that var is the first place to look.

## 5. Point the job at the repository

> ⚠️ **Verify these field labels on the first run.** Running dbt Jobs from code
> in GitHub was announced at FabCon in March 2026, but Microsoft's
> [dbt job configuration page](https://learn.microsoft.com/en-us/fabric/data-factory/dbt-job-configure)
> still documents only the adapter/profile surface and carries no source-control
> section. The field names below come from secondary sources. The *shape* — a
> provider, a repository, a branch, a project path — is right. Correct this
> section after the first successful connection.

| Setting | Value |
|---|---|
| Provider | GitHub |
| Repository | `rusloc/APP` |
| Branch | `develop` |
| dbt project path | repository root (`/` or blank) |
| Authentication | PAT (or OAuth, if offered) |

If it asks for a PAT, it wants the same kind of token as the workspace
connection: fine-grained, scoped to `rusloc/APP`, **Contents: Read and write**.
Full token setup and hygiene rules are in
[`fabric-git-integration.md` §2](fabric-git-integration.md#2-prerequisites--the-github-personal-access-token)
— do not re-derive them here. Whether one token can serve both the workspace
connection and the job, or whether each needs its own authorisation, is unknown;
find out on the first run and record the answer.

**Why the project directory is the root.** A GitHub-connected dbt Job is
configured around repository + branch, and subdirectory support was never
verified for this tenant. Keeping `dbt_project.yml` at the root means there is no
subdirectory setting to get wrong. This is the reason
[ADR-002](../adr/ADR-002-monorepo-layout.md) moved the project out of `DBT/`, and
it still holds.

## 6. Choose the command and the models

The top panel offers **Build**, **Compile**, and **Run**. Default is Build, which
runs models, tests, and snapshots together — that is what you want.

There is **no free-text command box.** Model selection lives in
**Advanced Settings → Run settings**, which offers two modes:

- *Run only selected models* — pick from the model tree. Do not use this: a
  hand-picked list rots the moment a model is added.
- *Run with advanced selectors* — selector expressions. Use this.

Target `scenario_a1`, the named selector already defined in
[`selectors.yml`](../../selectors.yml). `selectors.yml` states the standing rule:
a Fabric dbt Job targets a **named selector**, never a list of models.

> **The one thing to confirm on the first run:** whether the advanced-selector
> field honours `--selector scenario_a1` (a named selector read from the repo's
> `selectors.yml`) or whether it only accepts `--select` / `--exclude`
> expressions built in the UI. Microsoft's examples show the `--select` form.
> If named selectors are not honoured, the fallback that survives new models is
> `--select tag:domain:shop,tag:layer:staging` — the same intersection
> `scenario_a1` defines. Record which one worked.

### Advanced Settings → General

| Setting | Value | Note |
|---|---|---|
| Threads | `4` | Fabric catalog locks make higher counts slower, not faster |
| Fail fast | on | stop at the first failure while flow-testing |
| Full refresh | **off** | |

Threads come from here, not from `profiles.yml` — the job supplies its own
profile. Leave **Full refresh** off. It rebuilds every model from scratch,
ignoring incremental logic; on a fact table that is a visible outage, because
Fabric has no zero-downtime swap. Turning it on is an explicit, deliberate act.

## 7. Run and verify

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

In the job itself: the **Output** tab shows run status and model-level results,
**Compiled SQL** shows the rendered T-SQL dbt actually sent, and **Lineage view**
shows the dependency graph. Compiled SQL is the fastest way to catch a Fabric
dialect problem.

## 8. Commit the job item back to Git

The dbt Job **item definition** is a Git-supported Fabric item (Data Factory,
preview). Once it exists and runs, commit it from Fabric so it lands at:

```
fabric/workspaces/data-platform/<Job name>.DataBuildToolJob/
```

Two different artifacts, do not confuse them:

- **dbt project source** → repository root. Pulled by the job on execution.
- **dbt Job definition** → `fabric/workspaces/<key>/`. Synced by Workspace Git.

Never copy models into the job item's folder.

**Prerequisite:** the workspace must first be Git-connected to
`fabric/workspaces/data-platform` on `develop` — see
[`fabric-git-integration.md`](fabric-git-integration.md). That connection does
not exist yet.

> **Watch `dbt-content.json`.** *(Secondary source — community-reported, not in
> Microsoft's docs. Verify when it first matters.)* The committed item definition
> is reported to carry the target warehouse binding as a `workspaceId` +
> `artifactId` pair. With one workspace syncing one folder this is harmless. The
> moment a second workspace syncs the same folder, the binding points at the
> original workspace's warehouse — the reported fix is a `workspaceId` of
> `00000000-0000-0000-0000-000000000000`, meaning "current workspace", with the
> item's logical id. This is an **anti-patterns candidate** (`CAND` — hardcoded
> cross-workspace binding in a promoted item definition); promote it on the
> second sighting.

## 9. Batch 2

Reload `raw` with the `batch_2/` CSVs (truncate first for `customers` and
`products`; the other four depend on which scenario you are running — see
`scenarios.md` §0), then re-run the job. Nothing in the dbt project changes.

## Troubleshooting

| Symptom | Cause |
|---|---|
| No **dbt job** in the New item list | The **dbt jobs (preview)** tenant switch is off |
| Job cannot reach the repository | PAT expired, or missing **Contents: Read and write** |
| Job cannot find `dbt_project.yml` | Project path is not the repository root |
| Adapter authentication fails | Entra OAuth consent not granted for the job's identity |
| Permission denied creating views | Job identity is not a Workspace Admin and lacks warehouse create rights |
| `dbt debug` passes, `dbt run` cannot create objects | Target is a Lakehouse SQL analytics endpoint (read-only), not a Warehouse item |
| Everything builds into the wrong schema | The **Schema** field was left blank, or `use_flat_schemas` / `generate_schema_name.sql` |
| Selector matched nothing | Named selector not honoured by the UI — fall back to the `--select tag:` form in §6 |
| Job runs old code | It pulled a branch that has not received the merge |
| Every run re-installs packages | Expected — no build caching; the project compiles fresh each run |
| Uniqueness tests warn after batch 2 | Expected — the duplicate `order_id=1157` and the 20 re-sent events |

Error → cause → fix for dbt/Fabric errors generally:
`.claude/skills/dbt-fabric-warehouse/references/troubleshooting.md`

Microsoft references:
[dbt job overview](https://learn.microsoft.com/en-us/fabric/data-factory/dbt-job-overview) ·
[create a dbt job](https://learn.microsoft.com/en-us/fabric/data-factory/dbt-job-how-to) ·
[configure a dbt job](https://learn.microsoft.com/en-us/fabric/data-factory/dbt-job-configure)
