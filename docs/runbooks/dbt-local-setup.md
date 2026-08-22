# Runbook — local dbt setup

Getting a working local dbt against the Fabric Warehouse.

## Prerequisites

1. **Fill in** [`../architecture/fabric-workspaces.md`](../architecture/fabric-workspaces.md) —
   workspace GUID, SQL endpoint host, warehouse names, tenant id. Everything below
   is blocked on those values.
2. **Confirm the target is a Fabric Warehouse item**, not a Lakehouse SQL analytics
   endpoint. The endpoint is read-only; dbt cannot write to it. This is the single
   most common Fabric setup mistake.
3. **Confirm the dbt identity is a Workspace Admin**, or at least holds permission
   to create schemas and tables. The adapter does not support fine-grained `grants`.

## Install

```bash
python -m venv .venv
.venv\Scripts\activate           # Windows
pip install -U dbt-core dbt-fabric sqlfluff sqlfluff-templater-dbt pre-commit
```

Recent `dbt-fabric` bundles its own driver via `mssql-python` — you do **not** need
ODBC Driver 18, despite what older documentation says.

## Configure

```bash
cp config/examples/env.example .env      # gitignored; fill in
```

`profiles.yml` goes in `~/.dbt/` (Windows: `C:\Users\<user>\.dbt\profiles.yml`) and
**never** in this repository. Reference `.env` values with `env_var()`. A template
is at `.claude/skills/dbt-fabric-warehouse/assets/profiles.yml.example`; the
mechanics are in that skill's `references/profiles-and-auth.md`.

The profile name must be `iss_dwh`, matching `profile:` in `dbt_project.yml`.

## Authenticate

Entra ID only — Fabric has no SQL auth and no Windows auth.

```bash
az login --tenant <tenant-id>
```

CI uses a service principal with the client id and secret in GitHub Actions secrets.

## Validate

```bash
dbt deps          # installs packages.yml, writes package-lock.yml (commit it)
dbt debug         # connection — run after any profiles.yml change
dbt parse
dbt compile
```

`dbt debug` green means the connection works. `dbt parse` green means the project
resolves. Neither writes to the warehouse.

## Daily loop

```bash
dbt compile -s <model>      # then READ target/compiled/**/<model>.sql
dbt run     -s <model>
dbt test    -s <model>
```

**Always read the compiled T-SQL before running it.** Fabric rejects syntax that dbt
compiles happily — that inspection is where you catch it.

Never a full `dbt run` to validate one model. Never `--full-refresh` on a fact table
without explicit consent: Fabric has no zero-downtime swap, so it is a visible
outage.

Scheduled runs target a **selector**, not a model list:

```bash
dbt build --selector daily_core
```

## Troubleshooting

Error → cause → fix:
`.claude/skills/dbt-fabric-warehouse/references/troubleshooting.md`
