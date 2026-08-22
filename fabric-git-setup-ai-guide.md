# Fabric + Git Monorepo Setup Guide for AI Assistants

**File:** `fabric-git-setup-ai-guide.md`  
**Purpose:** Repository architecture and operating rules for a local AI coding assistant managing a Microsoft Fabric + GitHub + dbt monorepo.  
**Last architecture verification:** 2026-08-22  
**Primary development environment:** VS Code + Git + GitHub  
**Primary platform:** Microsoft Fabric

---

# 0. Executive instruction to the AI assistant

Treat this document as the repository architecture contract.

The goal is to maintain **one GitHub monorepo** that can contain:

- a large dbt project with hundreds of models;
- dbt macros, tests, seeds, snapshots, selectors, packages, and documentation;
- Microsoft Fabric notebooks;
- Fabric Data Pipelines;
- Fabric Warehouses and their SQL database projects;
- Power BI semantic models;
- Power BI reports;
- Fabric dbt Job definitions;
- Fabric Variable Libraries;
- Lakehouses and other Fabric Git-supported item definitions;
- Spark Job Definitions;
- Fabric Environments;
- Eventhouse / KQL / Eventstream / Real-Time items where used;
- GraphQL, User Data Functions, SQL databases, Dataflow Gen2, Copy Jobs, etc. where supported;
- reusable developer SQL;
- diagnostics/reconciliation SQL;
- Python and PowerShell utilities;
- architecture documentation;
- GitHub Actions / CI/CD automation.

The monorepo must remain:

1. compatible with Fabric Git integration;
2. safe to edit locally in VS Code;
3. scalable to hundreds or thousands of source files;
4. understandable by humans and AI assistants;
5. explicit about source-of-truth ownership;
6. free of duplicated deployed definitions;
7. suitable for DEV / TEST / PROD promotion.

The AI must optimize in this order:

```text
1. Fabric compatibility
2. Single source of truth
3. Git safety and history
4. Deployment correctness
5. Scalability
6. Local VS Code usability
7. Folder aesthetics
```

Do not reorganize the repository merely to make it look cleaner if doing so risks breaking Fabric item definitions or deployment bindings.

---

# 1. Core architecture

There are **two different Git consumption mechanisms** in this repository.

They must not be confused.

## 1.1 Fabric Workspace Git integration

Fabric Workspace Git integration consumes a folder containing Fabric item definitions.

Example:

```text
GitHub monorepo
└── fabric/
    └── workspaces/
        └── data-platform/
            ├── Load ERP.Notebook/
            ├── Daily Load.DataPipeline/
            ├── EnterpriseDW.Warehouse/
            ├── Sales.SemanticModel/
            ├── Sales.Report/
            └── Production Transform.DataBuildToolJob/
```

Fabric workspace configuration:

```text
Repository: <this repository>
Branch:     develop
Git folder: /fabric/workspaces/data-platform
```

Each Fabric workspace is connected to **one repository + branch + Git folder combination**.

Fabric sees only the connected Git folder.

## 1.2 Fabric dbt Job pulling a dbt project from GitHub

A GitHub-connected Fabric dbt Job independently pulls the dbt project from GitHub when it executes.

For the primary dbt project in this repository:

```text
GitHub monorepo root
├── dbt_project.yml
├── models/
├── macros/
├── tests/
├── seeds/
└── snapshots/
```

Execution flow:

```text
VS Code
   ↓
GitHub
   ↓
Fabric dbt Job
   ↓
dbt build / run / test
   ↓
target Warehouse
```

The dbt project is **not copied into `/fabric`** merely because the Fabric dbt Job definition itself is a Fabric Git-supported item.

Distinguish:

```text
dbt project source code
```

from:

```text
Fabric dbt Job item definition/configuration
```

They are different artifacts with different ownership.

---

# 2. Canonical monorepo structure

Use the following structure as the default target.

```text
<repo-root>/
│
├── README.md
├── fabric-git-setup-ai-guide.md
├── .gitignore
├── .env.example
│
│   # PRIMARY DBT PROJECT
│
├── dbt_project.yml
├── packages.yml
├── package-lock.yml
├── selectors.yml
│
├── models/
│   ├── sales/
│   │   ├── staging/
│   │   ├── intermediate/
│   │   └── marts/
│   │       ├── dimensions/
│   │       └── facts/
│   │
│   ├── finance/
│   │   ├── staging/
│   │   ├── intermediate/
│   │   └── marts/
│   │
│   ├── operations/
│   │   ├── staging/
│   │   ├── intermediate/
│   │   └── marts/
│   │
│   └── shared/
│       ├── staging/
│       ├── intermediate/
│       └── marts/
│
├── macros/
│   ├── generic/
│   ├── business/
│   └── utilities/
│
├── tests/
│   ├── generic/
│   └── singular/
│
├── seeds/
├── snapshots/
├── analyses/
│
│   # FABRIC WORKSPACE ITEM DEFINITIONS
│
├── fabric/
│   └── workspaces/
│       ├── data-platform/
│       │   └── <Fabric-generated item directories and real workspace folders>
│       ├── analytics/
│       │   └── <Fabric-generated item directories and real workspace folders>
│       └── finance/
│           └── <Fabric-generated item directories and real workspace folders>
│
│   # NON-DEPLOYED / DEVELOPER SQL
│
├── sql/
│   ├── investigations/
│   │   ├── sales/
│   │   ├── finance/
│   │   └── operations/
│   ├── reconciliation/
│   ├── administration/
│   ├── migrations/
│   └── scratch/
│
│   # SUPPORTING CODE
│
├── scripts/
│   ├── python/
│   ├── powershell/
│   ├── fabric-api/
│   └── github/
│
├── docs/
│   ├── architecture/
│   ├── domains/
│   ├── runbooks/
│   ├── data-contracts/
│   └── adr/
│
├── config/
│   └── examples/
│
├── .github/
│   ├── workflows/
│   ├── CODEOWNERS
│   └── pull_request_template.md
│
└── .vscode/
    ├── extensions.json
    └── settings.shared.json
```

Not every folder must exist immediately. Create folders only when they have a real use.

---

# 3. Why the primary dbt project stays at repository root

The repository root is intentionally also the root of the primary dbt project.

Do not move:

```text
dbt_project.yml
models/
macros/
tests/
seeds/
snapshots/
analyses/
```

under:

```text
/dbt
```

unless the currently configured Fabric GitHub dbt Job has first been verified to support the desired dbt project subdirectory.

Current GitHub-connected Fabric dbt Job setup is documented around repository + branch selection. The safe default is therefore:

```text
repository root = dbt project root
```

This is intentional architecture, not an accidental flat folder layout.

---

# 4. Fabric workspace layout strategy

## 4.1 One workspace

For a small solution:

```text
fabric/
└── workspaces/
    └── data-platform/
```

Configure Fabric DEV:

```text
Repository: <repo>
Branch:     develop
Git folder: /fabric/workspaces/data-platform
```

Configure Fabric PROD only if Git-connected PROD is part of the selected lifecycle strategy:

```text
Repository: <repo>
Branch:     main
Git folder: /fabric/workspaces/data-platform
```

Alternatively, DEV can be Git-connected and TEST/PROD can receive items through Fabric deployment pipelines.

## 4.2 Multiple workspaces

For a larger solution:

```text
fabric/
└── workspaces/
    ├── data-platform/
    ├── analytics/
    ├── finance/
    ├── data-science/
    └── real-time/
```

Each directory maps to a Fabric workspace.

Examples:

```text
Fabric workspace: Data Platform DEV
Git folder: /fabric/workspaces/data-platform
Branch: develop
```

```text
Fabric workspace: Analytics DEV
Git folder: /fabric/workspaces/analytics
Branch: develop
```

Do not mix items from separate Fabric workspaces into one Git folder unless that is deliberately how the Fabric workspace itself is organized.

## 4.3 Do not duplicate source by environment

Do **not** create:

```text
fabric/
├── dev/
├── test/
└── prod/
```

with three copies of the same item definitions.

Do **not** create:

```text
models-dev/
models-test/
models-prod/
```

Environment promotion should normally be represented through:

- Git branches;
- Fabric workspaces;
- Fabric deployment pipelines where appropriate;
- Fabric Variable Libraries;
- deployment rules / environment-specific bindings;
- dbt targets and runtime configuration;
- secure connections and credentials.

Source code should remain one logical source.

---

# 5. Fabric workspace subfolders vs local organizational folders

Inside a workspace Git root, folders must reflect the Fabric workspace structure.

Example:

```text
fabric/workspaces/data-platform/
├── ingestion/
│   ├── Load ERP.Notebook/
│   └── Daily Ingestion.DataPipeline/
├── transformation/
│   └── Production Transform.DataBuildToolJob/
└── warehouse/
    └── EnterpriseDW.Warehouse/
```

This is valid only when:

```text
ingestion
transformation
warehouse
```

represent actual Fabric workspace folders.

Do not arbitrarily create local type folders under a Fabric workspace Git root if they do not correspond to the Fabric workspace structure.

Fabric item directories are generated using a pattern similar to:

```text
{display name}.{public item type}
```

Examples may include:

```text
Load ERP.Notebook/
Daily Load.DataPipeline/
EnterpriseDW.Warehouse/
Sales.SemanticModel/
Executive Sales.Report/
Production Transform.DataBuildToolJob/
```

Preserve Fabric's generated names and metadata.

---

# 6. Fabric Git-supported artifacts

Microsoft Fabric evolves rapidly.

As of the verification date of this guide, Fabric Git integration supports many item categories, including:

## Data Engineering

- Environment
- GraphQL
- Lakehouse
- Notebook
- Spark Job Definition
- User Data Function

## Data Science

- machine learning experiments
- machine learning models
- Data Agents

## Data Factory

- Copy Job
- Dataflow Gen2
- Pipeline
- mirrored database items
- Airflow where supported
- dbt Job
- Operations Agent

## Real-Time Intelligence

- Activator
- Eventhouse
- Eventstream
- KQL database
- KQL queryset
- Real-Time Dashboard
- Maps
- additional preview RTI item types

## Data Warehouse

- Warehouse
- other supported warehouse/catalog item types

## Power BI

- Report
- Semantic Model
- Paginated Report
- Metrics Set
- Org App where supported

## Database

- SQL Database
- Cosmos Database where supported

## Graph

- Graph Model
- Graph QuerySet

## CI/CD

- Variable Library

Additional item types can be added by Microsoft over time.

### AI rule

When encountering an unfamiliar Fabric artifact:

1. do not assume it is Git-supported;
2. check current Microsoft Fabric Git integration documentation;
3. if supported, preserve its generated definition;
4. if unsupported, do not fabricate a Git representation for it;
5. document how the item is provisioned/deployed instead.

Unsupported items can exist in a Git-connected workspace but are not necessarily synchronized by Fabric Git.

---

# 7. Artifact routing matrix

This table is authoritative for deciding where code belongs.

| Artifact / code | Canonical Git location | How it reaches Fabric |
|---|---|---|
| dbt model | `/models/...` | Fabric dbt Job pulls GitHub dbt project |
| dbt macro | `/macros/...` | Fabric dbt Job pulls GitHub dbt project |
| dbt test | `/tests` and model YAML | Fabric dbt Job pulls GitHub dbt project |
| dbt seed | `/seeds` | Fabric dbt Job pulls GitHub dbt project |
| dbt snapshot | `/snapshots` | Fabric dbt Job pulls GitHub dbt project |
| dbt selectors | `/selectors.yml` | Fabric dbt Job / dbt runtime |
| Fabric dbt Job definition | `/fabric/workspaces/<ws>/...DataBuildToolJob/` | Fabric Workspace Git |
| Fabric Notebook | `/fabric/workspaces/<ws>/...Notebook/` | Fabric Workspace Git |
| Fabric Data Pipeline | `/fabric/workspaces/<ws>/...DataPipeline/` | Fabric Workspace Git |
| Fabric Warehouse definition | `/fabric/workspaces/<ws>/...Warehouse/` | Fabric Workspace Git |
| Warehouse table/view/procedure DDL | inside corresponding `.Warehouse` database project | Fabric Workspace Git / Warehouse schema deployment |
| Semantic Model | `/fabric/workspaces/<ws>/...SemanticModel/` | Fabric Workspace Git |
| Report | `/fabric/workspaces/<ws>/...Report/` | Fabric Workspace Git |
| Variable Library | corresponding Fabric-generated item directory | Fabric Workspace Git |
| Lakehouse definition | corresponding Fabric-generated item directory | Fabric Workspace Git |
| Environment | corresponding Fabric-generated item directory | Fabric Workspace Git |
| Spark Job Definition | corresponding Fabric-generated item directory | Fabric Workspace Git |
| Eventstream / KQL / RTI item | corresponding Fabric-generated item directory | Fabric Workspace Git |
| User Data Function | corresponding Fabric-generated item directory | Fabric Workspace Git |
| helper / diagnostic SQL | `/sql/...` | not automatically deployed |
| reconciliation SQL | `/sql/reconciliation/...` | not automatically deployed |
| admin SQL | `/sql/administration/...` | not automatically deployed |
| temporary SQL | `/sql/scratch/...` | not automatically deployed |
| Python utility | `/scripts/python/...` | not automatically deployed unless explicitly invoked |
| PowerShell utility | `/scripts/powershell/...` | not automatically deployed unless explicitly invoked |
| Fabric REST automation | `/scripts/fabric-api/...` | executed by developer or CI/CD |
| architecture docs | `/docs/...` | not deployed to Fabric |
| GitHub Actions | `/.github/workflows/...` | GitHub Actions |

Critical rule:

> A file being committed to Git does **not** mean Fabric automatically executes or deploys it.

Every artifact must have an explicit deployment/consumption route.

---

# 8. dbt structure for hundreds of models

Do not create one huge layer-first project such as:

```text
models/
├── staging/       # 200 files
├── intermediate/  # 200 files
└── marts/         # 200 files
```

For a large dbt project, organize **domain first, layer second**.

Use:

```text
models/
├── sales/
│   ├── staging/
│   ├── intermediate/
│   └── marts/
├── finance/
│   ├── staging/
│   ├── intermediate/
│   └── marts/
├── logistics/
│   ├── staging/
│   ├── intermediate/
│   └── marts/
└── shared/
```

This scales much better for ownership and navigation.

---

# 9. dbt domain conventions

Each domain should be self-contained enough to understand its transformations.

Example:

```text
models/
└── sales/
    ├── README.md
    ├── staging/
    │   ├── _sales__sources.yml
    │   ├── _sales__models.yml
    │   ├── stg_erp__orders.sql
    │   ├── stg_erp__shipments.sql
    │   └── stg_erp__invoices.sql
    ├── intermediate/
    │   ├── _sales__intermediate.yml
    │   ├── int_sales__shipment_invoice.sql
    │   └── int_sales__commission_base.sql
    └── marts/
        ├── _sales__marts.yml
        ├── dimensions/
        │   ├── dim_customer.sql
        │   └── dim_sales_manager.sql
        └── facts/
            ├── fct_sales.sql
            ├── fct_shipments.sql
            └── fct_commission.sql
```

Avoid one repository-wide `schema.yml` containing hundreds of models.

Keep YAML close to the models it describes.

---

# 10. dbt naming conventions

Recommended defaults:

## Staging

```text
stg_<source_system>__<entity>
```

Examples:

```text
stg_erp__orders
stg_erp__shipments
stg_crm__customers
```

## Intermediate

```text
int_<domain>__<purpose>
```

Examples:

```text
int_sales__shipment_invoice
int_sales__commission_base
int_finance__invoice_allocation
```

## Dimensions

```text
dim_<entity>
```

Examples:

```text
dim_customer
dim_sales_manager
dim_product
```

## Facts

```text
fct_<business_process>
```

Examples:

```text
fct_sales
fct_shipments
fct_commission
```

Use consistent naming unless the existing repository has a deliberate alternative convention.

Do not rename hundreds of existing models solely to match this guide without a migration plan because dbt model names may be dependencies or public contracts.

---

# 11. dbt dependency rules

Prefer:

```sql
{{ ref('model_name') }}
```

for dbt model dependencies.

Prefer:

```sql
{{ source('source_name', 'table_name') }}
```

for declared external sources.

Avoid hardcoded dependency chains such as:

```sql
select *
from production_schema.fact_sales
```

when the relation is logically owned by the same dbt project.

Hardcoded cross-system/cross-warehouse relations may be valid when required, but they must be documented.

---

# 12. dbt selectors, tags, and execution groups

For hundreds of models, do not configure Fabric jobs with long manually maintained model lists.

Use tags/selectors.

Recommended concepts:

```text
domain:sales
domain:finance
cadence:hourly
cadence:daily
cadence:weekly
tier:core
tier:reporting
```

Actual implementation can use dbt tags and `selectors.yml`.

Example conceptual selector:

```yaml
selectors:
  - name: daily_sales
    definition:
      intersection:
        - method: tag
          value: sales
        - method: tag
          value: daily
```

Then execution can target coherent graph subsets.

Also prefer graph-aware selection when appropriate:

```text
model+
+model
+model+
```

For CI, consider state/defer patterns where supported by the project workflow rather than rebuilding the entire project for every change.

---

# 13. dbt package management

Track:

```text
packages.yml
package-lock.yml
```

when package locking is used.

Do not track generated:

```text
dbt_packages/
target/
logs/
```

Update package versions deliberately.

Do not allow an AI assistant to bulk-upgrade dbt packages without validating compatibility.

---

# 14. dbt profiles and credentials

Do not commit:

```text
profiles.yml
```

unless it is an explicitly sanitized/example-only file with no secrets and the project intentionally requires it.

Normal local location:

```text
~/.dbt/profiles.yml
```

Windows equivalent:

```text
C:\Users\<user>\.dbt\profiles.yml
```

Credentials belong in secure local authentication, Fabric connections, GitHub secrets, workload identities/service principals where applicable, or other approved secret stores.

Never commit:

- PATs;
- passwords;
- client secrets;
- access tokens;
- refresh tokens;
- connection strings containing secrets;
- private keys.

---

# 15. Warehouse SQL ownership

Warehouse schema source must have one authority.

For a Fabric Warehouse represented in Git as:

```text
fabric/workspaces/data-platform/
└── EnterpriseDW.Warehouse/
    ├── .platform
    ├── <project>.sqlproj
    └── <schema object files>
```

the database project is the canonical source of Warehouse schema definitions.

Examples include:

```text
CREATE TABLE
CREATE VIEW
CREATE PROCEDURE
schema definitions
```

Do not maintain the same authoritative DDL again under `/sql` or inside a random scripts folder.

Microsoft Fabric Warehouse Git integration represents Warehouse schema in a database-project form and supports local development/build validation using SQL database project tooling.

---

# 16. dbt SQL vs Warehouse DDL vs developer SQL

## dbt model

Example:

```sql
select
    shipment_id,
    customer_id,
    amount
from {{ ref('stg_erp__shipments') }}
```

Location: `/models/...`  
Owner: dbt

## Warehouse DDL

Example:

```sql
CREATE TABLE [control].[LoadState]
(
    [ProcessName] VARCHAR(100) NOT NULL,
    [LastLoadedAt] DATETIME2 NULL
);
```

Location: `/fabric/workspaces/<workspace>/<Warehouse>.Warehouse/...`  
Owner: Fabric Warehouse database project

## Developer / diagnostic SQL

Example:

```sql
SELECT shipment_id, COUNT(*)
FROM dbo.shipments
GROUP BY shipment_id
HAVING COUNT(*) > 1;
```

Location: `/sql/investigations/...`  
Owner: developer tooling only  
Deployment: not automatic

---

# 17. Fabric item safety rules

Everything inside:

```text
/fabric/workspaces/<workspace>/
```

must be treated as Fabric item-definition territory.

The AI must not casually:

- rename an item directory;
- move an item directory;
- flatten an item;
- rewrite metadata;
- change logical IDs;
- merge multiple item definitions;
- split one item into local folders;
- regenerate `.platform`;
- invent missing definition files.

Fabric system files can include `.platform` or version-specific metadata files.

The logical item identity is important to Fabric Git synchronization.

Do not edit identity fields without explicit reason and validation.

---

# 18. Creating new Fabric artifacts

## Option A — Fabric-first bootstrap

Use this by default when unsure of the source format.

1. Create the item in the Fabric DEV workspace.
2. Configure the minimum required settings.
3. Commit/sync the item from Fabric to Git.
4. Pull the branch locally.
5. Inspect the Fabric-generated item directory.
6. Continue local development only in supported source files.

This avoids fabricating invalid item definitions.

## Option B — Code-first creation

Use only when:

- Microsoft documents the item's Git definition format;
- the repository already contains valid examples;
- the AI can reproduce the definition safely;
- dependencies and logical IDs are handled correctly.

If uncertain, use Fabric-first bootstrap.

---

# 19. Renaming Fabric artifacts

Renaming is not a normal folder-cleanup operation.

Before renaming:

1. identify dependencies;
2. identify report → semantic model bindings;
3. identify pipeline references;
4. identify logical IDs;
5. identify workspace folder impact;
6. identify deployment pipeline impact.

Do not assume renaming the Git directory alone renames the Fabric item.

---

# 20. Deleting Fabric artifacts

Deletion is potentially destructive.

Before deleting:

1. prove the item is obsolete;
2. search repository references;
3. inspect Fabric dependencies;
4. inspect dbt/pipeline/notebook references;
5. confirm target workspace impact;
6. make deletion in a dedicated commit;
7. preserve rollback capability.

Do not automatically delete an item merely because another item has a similar name.

---

# 21. Notebook rules

A Fabric Notebook may be represented in a source-control-friendly item directory.

Rules:

- preserve the Fabric item folder;
- edit supported notebook source content;
- preserve `.platform`;
- preserve notebook settings/resources required by Fabric;
- do not insert local credentials;
- do not commit large local outputs or temporary data;
- do not convert the notebook format arbitrarily;
- keep reusable pure-Python logic outside notebooks when it does not need to be a Fabric notebook.

If Python logic is reusable across many notebooks, consider `/scripts/python/` or a proper package/library strategy rather than copying functions into dozens of notebooks.

---

# 22. Data Pipeline rules

Fabric Data Pipelines are Fabric-owned item definitions.

Keep them under the mapped workspace folder.

Prefer pipelines for orchestration such as:

```text
ingestion
   ↓
validation
   ↓
dbt Job
   ↓
semantic model refresh
   ↓
notification / downstream flow
```

Fabric supports dbt Job activity in Data Pipelines.

Do not duplicate pipeline definitions as unrelated hand-maintained JSON elsewhere unless a generator/source-of-generation architecture is explicitly established.

---

# 23. Fabric dbt Job rules

Distinguish:

```text
A. Fabric dbt Job item definition
B. dbt project source
```

A belongs under `/fabric/workspaces/<workspace>/...`.

B belongs at repository root:

```text
dbt_project.yml
models/
...
```

A GitHub-connected Fabric dbt Job pulls code from the selected GitHub repository/branch when it runs.

The job can run commands such as:

```text
dbt build
dbt run
dbt test
dbt seed
dbt compile
dbt snapshot
```

Prefer `dbt build` for normal integrated execution unless the workload needs a more targeted command.

For large projects, configure selectors/tags rather than hundreds of explicit model entries.

---

# 24. Semantic Model rules

Semantic Models are Fabric / Power BI item definitions.

Keep them inside the corresponding Fabric workspace Git folder.

Where the model uses source-control-friendly granular definitions such as TMDL:

- make targeted changes;
- preserve IDs and dependency bindings;
- avoid meaningless bulk formatting;
- do not regenerate the whole model for small changes;
- validate report dependencies.

Do not store the same semantic model as multiple canonical formats unless there is an intentional conversion/build process.

---

# 25. Report rules

Reports must remain in their Fabric-supported Git representation.

Keep report definitions together with their item metadata.

Be aware of the dependency:

```text
Report
   ↓
Semantic Model
```

Changing semantic model identity/path can break reports.

Never rename or move a semantic model item just for folder aesthetics without checking report dependencies.

---

# 26. Variable Library and environment configuration

Where appropriate, use Fabric Variable Library items for environment-dependent values that Fabric supports managing through this mechanism.

Examples:

```text
workspace identifiers
warehouse names
lakehouse names
endpoint values
environment labels
```

Do not hardcode DEV values into source definitions expected to promote to TEST/PROD.

Keep secrets out of Git even when configuration values are versioned.

A Variable Library is configuration, not a secret vault.

---

# 27. Lakehouses and non-code Fabric resources

Some Fabric item definitions are Git-supported even though the actual data is not stored in Git.

Do not assume:

```text
Lakehouse Git definition
```

means:

```text
Lakehouse data is stored in Git
```

Git stores supported item definitions/metadata/source, not bulk OneLake data.

---

# 28. Source code vs data

Never commit production data merely because source code refers to it.

Do not put into Git:

- OneLake data extracts;
- large Parquet/Delta outputs;
- Warehouse table exports;
- secret-bearing config dumps;
- temporary CSV extracts;
- notebook execution dumps.

Small dbt seed files are an intentional exception when they are genuine version-controlled reference data.

---

# 29. SQL helper structure

Use:

```text
sql/
├── investigations/
│   ├── sales/
│   ├── finance/
│   └── operations/
├── reconciliation/
├── administration/
├── migrations/
└── scratch/
```

`investigations` = troubleshooting and analytical queries.  
`reconciliation` = repeatable cross-system checks.  
`administration` = operational/admin queries.  
`migrations` = temporary migration aids.  
`scratch` = short-lived local exploration.

---

# 30. Scripts structure

Use:

```text
scripts/
├── python/
├── powershell/
├── fabric-api/
└── github/
```

Prefer idempotent automation.

A script that mutates Fabric should support:

- explicit target environment;
- dry-run where practical;
- clear error handling;
- non-zero exit code on failure;
- no embedded credentials.

---

# 31. Documentation structure

Use:

```text
docs/
├── architecture/
├── domains/
├── runbooks/
├── data-contracts/
└── adr/
```

Examples:

```text
docs/architecture/platform-overview.md
docs/architecture/git-fabric-flow.md
docs/architecture/environment-strategy.md
docs/domains/sales/README.md
docs/runbooks/dbt-job-failure.md
docs/runbooks/warehouse-deployment-failure.md
docs/adr/ADR-001-monorepo.md
```

Use ADRs for architecture decisions future developers/AI assistants might otherwise reverse unintentionally.

---

# 32. README hierarchy

For a large repository, documentation should be local enough to be useful.

Possible examples:

```text
README.md
models/sales/README.md
models/finance/README.md
```

Do not place arbitrary files inside Fabric item directories unless the item definition allows them.

Workspace-level documentation is safer under `/docs/` unless placement inside the connected Fabric Git root is known to be acceptable.

---

# 33. Git branch strategy

Default:

```text
feature/*
   ↓
Pull Request
   ↓
develop
   ↓
DEV validation
   ↓
Pull Request / release
   ↓
main
   ↓
TEST / PROD promotion
```

Do not make substantial development changes directly on `main`.

Examples:

```text
feature/add-sales-commission
fix/shipment-allocation
chore/upgrade-dbt-package
```

---

# 34. DEV / TEST / PROD strategy

Recommended lifecycle:

```text
Git feature branch
      ↓
Pull Request
      ↓
develop
      ↓
Fabric DEV workspace
      ↓
validation
      ↓
main / release
      ↓
Fabric deployment pipeline
      ↓
TEST
      ↓
PROD
```

An alternative is branch-connected DEV/TEST/PROD workspaces, but do not create three copies of source in the repository.

Microsoft's general Fabric CI/CD guidance favors Git for development and deployment pipelines for controlled environment promotion where applicable.

Choose one lifecycle deliberately and document it.

---

# 35. GitHub Actions / CI

A pull request should validate as much as practical without touching PROD.

Potential stages:

```text
1. repository structure validation
2. secret scanning
3. YAML validation
4. dbt deps
5. dbt parse
6. dbt compile
7. dbt tests against safe CI target where available
8. SQL database project build
9. linting / formatting
10. dependency checks
```

Do not run destructive production deployment from a normal PR validation workflow.

---

# 36. dbt CI for a large project

For hundreds of models, avoid unnecessary full builds on every code change when selective CI is safely available.

Consider:

- dbt parse/compile on every PR;
- changed-model selection;
- state-based selection;
- graph-aware downstream selection;
- domain selectors;
- targeted integration build against a safe CI schema.

Do not sacrifice correctness merely to reduce CI duration.

---

# 37. CODEOWNERS

For large teams/domains, use `.github/CODEOWNERS`.

Example concept:

```text
/models/sales/                    @sales-data-team
/models/finance/                  @finance-data-team
/fabric/workspaces/analytics/     @bi-team
/fabric/workspaces/data-platform/ @data-platform-team
```

Do not invent GitHub team names; use actual repository teams when known.

---

# 38. `.gitignore`

Merge these rules into the existing `.gitignore`; do not overwrite useful existing rules.

```gitignore
# Python
.venv/
venv/
__pycache__/
*.pyc
.pytest_cache/

# dbt generated
target/
logs/
dbt_packages/

# dbt local profile
profiles.yml

# environment / secrets
.env
.env.*
!.env.example

# SQL database project output
**/bin/
**/obj/

# temp files
tmp/
temp/
*.tmp

# OS
.DS_Store
Thumbs.db

# VS Code
.vscode/*
!.vscode/extensions.json
!.vscode/settings.shared.json
```

Before adding a broad ignore rule, verify it will not hide a required Fabric item file.

---

# 39. VS Code setup

Open the entire repository root as the VS Code workspace.

Recommended extension categories:

- Python;
- dbt tooling;
- YAML;
- MSSQL;
- SQL Database Projects;
- PowerShell;
- Git tooling.

Do not require one specific third-party extension unless the repository explicitly standardizes on it.

Use a local `.venv` if desired, but do not commit it.

---

# 40. Local bootstrap procedure

When creating the repository from scratch:

1. Clone/create the Git repository.
2. Create root governance files: `README.md`, this guide, `.gitignore`, `.env.example`.
3. Establish the primary dbt project at repository root.
4. Validate `dbt debug` and `dbt parse` when configured.
5. Create a workspace root such as `fabric/workspaces/data-platform/`.
6. Connect the Fabric DEV workspace to that exact Git folder.
7. Prefer creating Fabric items in Fabric first.
8. Commit/sync Fabric → Git.
9. Pull generated definitions locally.
10. Validate Git, dbt, Warehouse projects, and Fabric item structure.

Do not invent Fabric item definitions merely to fill the folder tree.

---

# 41. Existing repository alignment procedure

When the user asks to align or organize the repository, follow this process.

## Phase 1 — discover

Run read-only inspection first:

```bash
git rev-parse --show-toplevel
git status --short
git branch --show-current
git remote -v
```

Inspect the tree and identify:

```text
dbt_project.yml
packages.yml
selectors.yml
*.sqlproj
.platform
*.Notebook/
*.Warehouse/
*.DataPipeline/
*.SemanticModel/
*.Report/
*.DataBuildToolJob/
*.Lakehouse/
*.Environment/
notebook-content.*
profiles.yml
.env*
target/
logs/
dbt_packages/
```

Do not move files yet.

## Phase 2 — classify

Assign each relevant path:

| Class | Meaning |
|---|---|
| DBT_SOURCE | canonical dbt project |
| FABRIC_ITEM | Fabric-generated item definition |
| WAREHOUSE_DDL | canonical Warehouse database-project source |
| DEV_SQL | diagnostics/helper/reconciliation SQL |
| SCRIPT | reusable Python/PowerShell/API automation |
| DOC | documentation |
| CI_CD | GitHub/automation definitions |
| LOCAL_ONLY | generated, secret, local environment |
| UNKNOWN | ownership not yet established |

Do not move `UNKNOWN` files until inspected.

## Phase 3 — identify sources of truth

Search for duplicate logical definitions.

Example:

```text
models/fct_sales.sql
sql/fact_sales.sql
fabric/...Warehouse/.../FactSales.sql
```

Determine whether each is a dbt transformation, Warehouse DDL, diagnostic query, or legacy duplicate.

Do not silently preserve two canonical production definitions.

## Phase 4 — create a migration map

Before mutation, produce:

```text
CURRENT PATH                           -> TARGET PATH
------------------------------------------------------------
dbt/models/...                         -> models/...
queries/debug_shipments.sql            -> sql/investigations/...
scripts/deploy.ps1                     -> scripts/powershell/...
<existing Fabric-generated path>       -> preserve or move only with plan
```

## Phase 5 — migrate

1. prefer `git mv`;
2. preserve history;
3. separate structural moves from logic changes;
4. do not bulk-format while migrating;
5. do not rewrite Fabric metadata;
6. do not delete old files until replacement is validated;
7. never commit credentials.

## Phase 6 — validate

Validate Git, dbt, SQL database projects, and Fabric definitions.

---

# 42. Git validation

Always inspect:

```bash
git status
git diff --stat
git diff --name-status
```

Look for:

- unexpected deletions;
- accidental secrets;
- huge generated folders;
- renamed Fabric items;
- removed `.platform` files.

---

# 43. dbt validation

When available:

```bash
dbt deps
dbt debug
dbt parse
dbt compile
```

Run `dbt build` only against a safe development/CI target.

Verify:

- `dbt_project.yml` resolves;
- models resolve;
- sources resolve;
- macros compile;
- packages install;
- selectors parse;
- no local profile or secrets are tracked.

---

# 44. Warehouse database project validation

For each `.sqlproj`:

- use supported SQL Database Projects tooling;
- build the project;
- resolve references/syntax errors;
- do not casually upgrade SDK versions;
- prefer Fabric-generated/current project definitions.

Fabric Warehouse Git schema deployment behavior is database-project/DacFx based and continues to evolve.

Use current Microsoft documentation for errors related to project format or SDK version.

---

# 45. Fabric definition validation

For every Fabric item:

- item directory exists;
- expected metadata/system file exists;
- `.platform` is preserved where used;
- definition files remain in the item directory;
- item logical identity is not changed accidentally;
- dependencies remain valid.

Do not create orphan `.platform` files.

---

# 46. Secrets validation

Search before commit.

Examples:

```bash
git grep -n "password"
git grep -n "client_secret"
git grep -n "token"
git grep -n "PAT"
```

Also inspect staged files.

Never assume `.gitignore` protects a secret that was already committed.

---

# 47. Change-management rules

Prefer small, purposeful commits.

Examples:

```text
chore(repo): establish monorepo folders
refactor(dbt): organize sales models by domain
chore(fabric): add workspace item definitions
chore(sql): separate diagnostics from deployed DDL
ci: add dbt parse validation
docs: document Fabric deployment flow
```

Avoid one giant commit containing moves, model rewrites, Fabric item renames, package upgrades, and deployment changes.

---

# 48. Adding a new dbt domain

Procedure:

1. define domain name;
2. create `models/<domain>/staging`, `intermediate`, `marts`;
3. add a domain README if useful;
4. define sources near staging;
5. add naming/tags;
6. add selectors only if operationally required;
7. add ownership/CODEOWNERS where used;
8. validate dbt parse/compile.

Do not create cross-domain duplication when a shared model should exist once.

---

# 49. Adding a new Fabric workspace

Procedure:

1. choose a stable workspace key, e.g. `data-platform`, `analytics`, `finance`;
2. create `fabric/workspaces/<key>/`;
3. configure the Fabric workspace Git connection to exactly that folder;
4. bootstrap items from Fabric;
5. sync to Git;
6. pull locally;
7. document the workspace role under `/docs/`.

Do not copy items from another workspace folder merely to initialize it unless the lifecycle design explicitly calls for that.

---

# 50. Adding a new Fabric item

Procedure:

1. verify current Git support;
2. identify target Fabric workspace;
3. identify target Fabric workspace folder;
4. create item in DEV Fabric by default;
5. sync/commit Fabric → Git;
6. pull locally;
7. inspect generated source;
8. develop locally if supported;
9. validate dependencies;
10. PR.

---

# 51. Adding a new Warehouse object

Determine ownership first.

If the object is dbt-generated transformation output, it is a dbt model. Do not also add a static `CREATE TABLE` for the same output unless architecture explicitly requires pre-created relations.

If the object is a platform schema/control object, place it in the Warehouse database project.

Examples:

- control tables;
- stored procedures;
- permanent utility views;
- schemas;
- supported database-level objects.

Avoid competing ownership.

---

# 52. Adding SQL source files

When the user says "add SQL source", first classify it:

```text
1. dbt transformation SQL?
2. Warehouse DDL?
3. diagnostic query?
4. migration?
5. reconciliation?
6. admin query?
```

Route accordingly.

Never dump all `.sql` files into a generic folder.

---

# 53. Dependency management

Before moving/renaming anything, search dependencies.

Potential dependency types:

```text
dbt ref()
dbt source()
pipeline item references
Notebook references
Warehouse cross-object references
Report → Semantic Model
Semantic Model → data source
Fabric item logical IDs
workspace folder paths
GitHub workflow paths
CODEOWNERS paths
documentation links
```

Use repository-wide search before structural changes.

---

# 54. Cross-workspace dependencies

Cross-workspace dependencies require extra caution.

A Git folder boundary is also an ownership/deployment boundary.

When workspace A depends on workspace B:

- document the dependency;
- avoid hidden hardcoded IDs;
- use environment-aware configuration where possible;
- test promotion order;
- do not assume Git sync resolves runtime dependencies automatically.

---

# 55. Fabric Git vs deployment pipelines

Use the correct tool for the correct stage.

```text
Git
= source control + developer collaboration + workspace synchronization
```

```text
Deployment Pipeline
= controlled promotion across environments
```

A mature lifecycle can use:

```text
VS Code
  ↓
GitHub
  ↓
Fabric DEV workspace
  ↓
Deployment Pipeline
  ↓
TEST
  ↓
PROD
```

Do not duplicate source to imitate a deployment pipeline.

---

# 56. Pull-request requirements

A normal PR should explain:

- what changed;
- which domain/workspace is affected;
- whether Fabric sync is required;
- whether a Warehouse schema change is involved;
- whether a dbt full-refresh is required;
- whether downstream semantic models/reports are affected;
- how the change was validated.

For schema-breaking changes, explicitly identify downstream impact.

---

# 57. Destructive operations

The AI must not automatically:

- force-push;
- reset `main`;
- delete Fabric items;
- deploy to PROD;
- run destructive SQL;
- truncate production tables;
- regenerate logical IDs;
- modify production credentials;
- overwrite Fabric connections;
- rename a Warehouse;
- rename Semantic Models with dependent reports;
- bulk-delete dbt models;
- run `dbt build --full-refresh` against PROD.

Require explicit user intent and appropriate safeguards.

---

# 58. AI behavior when uncertain

If the requested operation is safe and reversible, inspect and make a best-effort change.

If the operation risks Fabric identity/deployment correctness:

1. inspect current structure;
2. verify current Microsoft documentation if needed;
3. preserve the existing Fabric definition;
4. explain uncertainty in the change summary;
5. avoid destructive guesses.

Do not fabricate proprietary Fabric JSON formats from memory when a valid item can be generated by Fabric itself.

---

# 59. Repository invariants

Maintain these invariants:

```text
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

---

# 60. Quick decision tree

When a new file appears:

```text
Is it a dbt model/macro/test/seed/snapshot?
    YES → primary dbt project

Is it a Fabric-generated item definition?
    YES → corresponding /fabric/workspaces/<workspace>/ path

Is it Warehouse schema DDL?
    YES → corresponding .Warehouse database project

Is it ad-hoc/reconciliation/admin SQL?
    YES → /sql

Is it reusable local automation?
    YES → /scripts

Is it documentation?
    YES → /docs

Is it generated/local/secret?
    YES → local only + .gitignore

Still unclear?
    → classify as UNKNOWN and inspect before moving.
```

---

# 61. Recommended high-level architecture

```text
                           GitHub Monorepo
                                  │
        ┌─────────────────────────┼──────────────────────────┐
        │                         │                          │
        ▼                         ▼                          ▼
  Primary dbt project      Fabric workspace defs       Developer tooling
  dbt_project.yml          /fabric/workspaces/*        /sql
  /models                  Fabric-generated items      /scripts
  /macros                                              /docs
        │                         │
        │ GitHub dbt pull         │ Fabric Git sync
        ▼                         ▼
  Fabric dbt Job          Fabric DEV Workspace(s)
        │                         │
        └───────────────┬─────────┘
                        ▼
               Fabric data platform
                        │
                   validation
                        │
                        ▼
                deployment pipeline
                        │
                 TEST → PROD
```

---

# 62. Suggested physical example

```text
fabric-enterprise-bi/
│
├── README.md
├── fabric-git-setup-ai-guide.md
├── .gitignore
├── .env.example
│
├── dbt_project.yml
├── packages.yml
├── package-lock.yml
├── selectors.yml
│
├── models/
│   ├── sales/
│   │   ├── staging/
│   │   │   ├── _sales__sources.yml
│   │   │   ├── stg_erp__orders.sql
│   │   │   ├── stg_erp__shipments.sql
│   │   │   └── stg_erp__invoices.sql
│   │   ├── intermediate/
│   │   │   └── int_sales__shipment_invoice.sql
│   │   └── marts/
│   │       ├── dimensions/
│   │       │   ├── dim_customer.sql
│   │       │   └── dim_sales_manager.sql
│   │       └── facts/
│   │           ├── fct_sales.sql
│   │           └── fct_shipments.sql
│   ├── finance/
│   │   ├── staging/
│   │   ├── intermediate/
│   │   └── marts/
│   └── shared/
│
├── macros/
├── tests/
├── seeds/
├── snapshots/
│
├── fabric/
│   └── workspaces/
│       ├── data-platform/
│       │   ├── ingestion/
│       │   │   ├── Load ERP.Notebook/
│       │   │   └── Daily Ingestion.DataPipeline/
│       │   ├── transformation/
│       │   │   └── Warehouse Transform.DataBuildToolJob/
│       │   └── warehouse/
│       │       └── EnterpriseDW.Warehouse/
│       └── analytics/
│           ├── semantic/
│           │   ├── Sales.SemanticModel/
│           │   └── Finance.SemanticModel/
│           └── reports/
│               ├── Sales.Report/
│               └── Finance.Report/
│
├── sql/
│   ├── investigations/
│   ├── reconciliation/
│   ├── administration/
│   └── migrations/
│
├── scripts/
│   ├── python/
│   ├── powershell/
│   └── fabric-api/
│
├── docs/
│   ├── architecture/
│   ├── domains/
│   ├── runbooks/
│   └── adr/
│
└── .github/
    ├── workflows/
    └── CODEOWNERS
```

Important: the example folders `ingestion/`, `transformation/`, `warehouse/`, `semantic/`, and `reports/` inside `/fabric/workspaces/...` should exist only if they correspond to actual Fabric workspace folders. They are not mandatory local type folders.

---

# 63. What "GitHub is the source of truth" means here

## dbt

Canonical transformation source lives in GitHub and Fabric dbt Job consumes it.

## Fabric items

Canonical version-controlled item definitions live in GitHub and Fabric Git synchronizes supported items.

## Warehouse schema

Canonical version-controlled schema representation is the Warehouse database project in Git.

## Helper SQL/scripts/docs

Canonical source lives in GitHub, but these files are not necessarily consumed by Fabric automatically.

GitHub being the source of truth does **not** mean every file is executed by Fabric.

---

# 64. Current Microsoft Fabric facts used by this guide

At the verification date:

- Fabric Git supports GitHub, GitHub Enterprise cloud, and Azure DevOps cloud.
- A Fabric workspace can connect to a subfolder containing Fabric items.
- Each Fabric item is represented by its own item directory.
- Fabric item directories contain definition files and system metadata such as `.platform` in the current source format.
- Fabric Git supports a broad and expanding set of item types including Notebook, Pipeline, Warehouse, Semantic Model, Report, Variable Library, Environment, Lakehouse, Spark Job Definition, dbt Job, and many others.
- GitHub-connected Fabric dbt Jobs can pull the dbt project from the selected branch on execution.
- Fabric dbt Jobs support core dbt commands and selector-based targeting.
- Fabric Warehouse Git integration represents schema as a database project with individual SQL files.
- Fabric supports local Warehouse database-project development in VS Code.
- Fabric Data Pipelines can orchestrate dbt Job activities.
- Microsoft Fabric CI/CD guidance supports Git-centric development and deployment pipelines for controlled promotion.

Some capabilities remain in preview and may change.

---

# 65. Current Microsoft documentation references

Use current Microsoft Learn pages as the source of truth for Fabric-specific behavior.

## Git integration overview

https://learn.microsoft.com/en-us/fabric/cicd/git-integration/intro-to-git-integration

## Git source code format

https://learn.microsoft.com/en-us/fabric/cicd/git-integration/source-code-format

## Fabric CI/CD overview

https://learn.microsoft.com/en-us/fabric/cicd/cicd-overview

## Deployment pipelines

https://learn.microsoft.com/en-us/fabric/cicd/deployment-pipelines/intro-to-deployment-pipelines

## Fabric Warehouse Git integration

https://learn.microsoft.com/en-us/fabric/data-warehouse/git-integration

## Fabric Warehouse local Git development

https://learn.microsoft.com/en-us/fabric/data-warehouse/how-to-git-integration

## Fabric Warehouse Git troubleshooting

https://learn.microsoft.com/en-us/fabric/data-warehouse/troubleshoot-git-integration

## Run dbt project from GitHub

https://learn.microsoft.com/en-us/fabric/data-factory/dbt-run-github

## Fabric dbt Job overview

https://learn.microsoft.com/en-us/fabric/data-factory/dbt-job-overview

## Fabric dbt Job configuration

https://learn.microsoft.com/en-us/fabric/data-factory/dbt-job-configure

## dbt Job activity in Fabric Pipeline

https://learn.microsoft.com/en-us/fabric/data-factory/dbt-job-activity

---

# 66. Mandatory response behavior for the local AI assistant

When asked to modify this repository, do not immediately mutate the tree.

For non-trivial repository changes, first establish:

```text
Detected:
- Git root
- current branch
- Fabric workspace roots
- dbt project root
- Warehouse database projects
- likely helper SQL
- local/generated folders
- duplicates or ambiguous ownership
```

Then establish:

```text
proposed moves
risk level
validation plan
```

Then make reversible changes.

After completing the work, report:

```text
Changed:
- paths moved/created
- source-of-truth decisions
- config changes

Validated:
- Git
- dbt
- SQL project
- Fabric structure

Unresolved:
- anything requiring Fabric portal/config/dependency confirmation
```

---

# 67. Final rule

The monorepo is not merely a folder collection.

It is a set of explicit source/deployment contracts:

```text
dbt source
    → Fabric dbt execution

Fabric item definitions
    → Fabric Workspace Git

Warehouse database project
    → Fabric Warehouse schema

helper SQL/scripts
    → developer/CI tools

main/develop/release lifecycle
    → environment promotion
```

Any future restructuring must preserve these contracts.

When in doubt:

```text
do not duplicate,
do not invent,
do not destroy identity,
and do not assume Git deployment behavior.
```

Inspect first, verify Fabric behavior when necessary, then make the smallest correct change.
