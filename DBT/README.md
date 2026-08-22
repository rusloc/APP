# DBT — the dbt project root

**This folder is intentionally empty.** The dbt project has not been scaffolded yet.

Why: scaffolding produces a `profiles.yml` and a connection that cannot be validated until the Fabric workspace GUID, SQL endpoint host, and warehouse names exist. A scaffold that `dbt debug` cannot verify is a scaffold nobody trusts. See [ADR-0001](../docs/architecture/decisions/ADR-0001-dbt-project-in-app-repo.md) for why the project lives here rather than in the sibling `rusloc/ISS_DBT` repo.

## Prerequisites

1. **Fill in** [`../context/datasources/sources.md`](../context/datasources/sources.md) — workspace GUID, SQL endpoint host, dev/prod warehouse names, tenant id. Everything below is blocked on this.
2. **Confirm the target is a Fabric Warehouse item**, not a Lakehouse SQL analytics endpoint. The endpoint is read-only; dbt cannot write to it.
3. **Confirm the dbt identity is a Workspace Admin** — or at least holds permission to create schemas and tables. The adapter does not support fine-grained `grants`.
4. **Python venv** with `dbt-core>=1.9,<2.0` and `dbt-fabric>=1.9,<2.0`. Recent `dbt-fabric` bundles its own driver via `mssql-python` — you do **not** need to install ODBC Driver 18, despite what older docs say.

## Scaffold

```bash
python .claude/skills/dbt-fabric-warehouse/scripts/scaffold_project.py iss_dwh --dest DBT
```

Run from the repo root. The project name must match `^[a-z][a-z0-9_]*$`; the script refuses a non-empty destination without `--force` — so **this README moves or gets merged** rather than blocking the run.

It lays down `dbt_project.yml`, `packages.yml` (tsql-utils), `profiles.yml.example`, `.env.example`, `requirements.txt`, `.sqlfluff`, `.pre-commit-config.yaml`, `.vscode/`, a GitHub Actions CI workflow, macros (`surrogate_key`, `generate_schema_name`, `audit_columns`, `constraints`, `ops`), and example staging/mart/utility models.

**Delete the `example_source` models** once real sources land. They exist to show the shape, not to ship.

## Then

```bash
cp DBT/.env.example DBT/.env      # fill FABRIC_SQL_HOST, FABRIC_WAREHOUSE_DEV, FABRIC_WORKSPACE_ID
cp DBT/profiles.yml.example ~/.dbt/profiles.yml
az login --tenant <tenant-id>
cd DBT && dbt deps && dbt debug
pre-commit install
```

`.env` and `profiles.yml` are gitignored and must stay that way.

## Daily loop, once running

```bash
dbt compile -s <model>          # then READ DBT/target/compiled/**/<model>.sql before running anything
dbt run     -s <model>
dbt test    -s <model>
```

Never a full `dbt run` to validate one model. Never `--full-refresh` on a fact table without explicit consent — Fabric has no zero-downtime swap, so it is a visible outage.

## Conventions

Layer naming, folder layout, YAML standards, and the ten non-negotiable Fabric T-SQL dialect rules live in the skill:

→ [`.claude/skills/dbt-fabric-warehouse/`](../.claude/skills/dbt-fabric-warehouse/) — start at `SKILL.md`, then the `references/*.md` that matches the task.

Architecture and layer model → [`../docs/architecture/DESIGN.md`](../docs/architecture/DESIGN.md)
