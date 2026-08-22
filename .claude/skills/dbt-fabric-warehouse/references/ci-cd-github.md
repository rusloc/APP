# CI/CD with GitHub for dbt → Fabric Warehouse

## Branching and environments

| Git | dbt target | Fabric warehouse | Who writes |
|---|---|---|---|
| feature branch | `dev` | `dwh_dev` (shared), schema `dev_<user>_*` | developer via `az login` |
| PR | `ci` | `dwh_dev` or dedicated `dwh_ci`, schema `ci_<run_id>_*` | GitHub Actions SP |
| `main` | `prod` | `dwh_prod` | GitHub Actions SP (deploy job) |

Use separate warehouse items for dev/CI vs prod. Fabric Deployment Pipelines can promote *warehouse items* between workspaces, but dbt already rebuilds from code, so the simplest reliable approach is: one warehouse per environment, dbt deploys to each from GitHub, raw data landed by Fabric pipelines into each.

## Secrets and variables in GitHub

Repository (or environment-scoped) **secrets**: `AZURE_TENANT_ID`, `AZURE_CLIENT_ID`, `AZURE_CLIENT_SECRET`.
**Variables**: `FABRIC_SQL_HOST`, `FABRIC_WAREHOUSE_CI`, `FABRIC_WAREHOUSE_PROD`, `FABRIC_WORKSPACE_ID`.

Use GitHub **Environments** (`ci`, `production`) so prod deploys can require an approval and prod secrets are not exposed to PR jobs from forks.

Prefer **OIDC federated credentials** on the Entra app over a client secret where the org allows it (`azure/login@v2` with `id-token: write`), then `authentication: environment`/`auto`. The template uses a client secret because it works everywhere; swap when ready.

## Workflow (`assets/.github/workflows/dbt-ci.yml`)

Jobs:

1. **lint** — checkout, setup-python, `pip install -r requirements.txt`, `pre-commit run --all-files` (sqlfluff with `templater = jinja` in CI to avoid needing a live connection for linting, or provide the CI profile).
2. **slim-ci** (on `pull_request`) — write `profiles.yml` from env, `dbt deps`, download the latest prod `manifest.json` artifact, `dbt build -s state:modified+ --defer --state ./prod-state --target ci --fail-fast`, then `dbt run-operation drop_ci_schemas` in an `always()` cleanup step so the warehouse doesn't fill with `ci_<run_id>` schemas.
3. **deploy-prod** (on `push` to `main`, environment `production`) — `dbt deps`, `dbt snapshot`, `dbt build --target prod`, `dbt source freshness`, `dbt docs generate`, upload `target/manifest.json` as artifact `prod-manifest` (consumed by slim CI) and optionally publish docs to GitHub Pages.

Runner: `ubuntu-latest` is fine — `dbt-fabric` with `mssql-python` runs on Linux without ODBC setup. If the adapter version in use still needs pyodbc, add the `msodbcsql18` install step (commented in the template).

Concurrency: `concurrency: {group: dbt-prod, cancel-in-progress: false}` on the deploy job so two merges don't run dbt against prod simultaneously (catalog locks + half-built tables).

## Writing profiles.yml in CI

Don't commit a profile. Generate it in the job:

```yaml
- name: Write profiles.yml
  run: |
    mkdir -p ~/.dbt
    cp profiles.yml.example ~/.dbt/profiles.yml
  env: {}   # the example file reads everything from env_var()
```

`profiles.yml.example` in the repo contains only `env_var()` references, so it's safe to commit and doubles as documentation.

## State / defer

- Prod job uploads `target/manifest.json`. Slim CI downloads it with `dawidd6/action-download-artifact` (cross-workflow) or `actions/download-artifact` if same workflow. Retention: set `retention-days: 90`.
- Local devs can run `gh run download -n prod-manifest -D prod-artifacts` for the same benefit.

## Scheduling production runs

Options, in order of simplicity:
1. **GitHub Actions `schedule:` cron** calling the same deploy job (`dbt build --target prod`). Free, visible next to the code, fine for hourly/daily.
2. **Fabric Data Factory pipeline** with a dbt activity / Notebook running `dbt build` inside Fabric — keeps orchestration inside the tenant; coordinate with the GitHub deploy so both don't run together.
3. **dbt Jobs in Fabric** (Microsoft's managed dbt orchestration, previewed Dec 2025) — check current availability before recommending; if available it removes the need for cron in GitHub.

## Rollback

- Because everything is rebuilt from code, rollback = revert the merge commit and re-run deploy.
- For data-level rollback use Fabric **warehouse snapshots** (adapter-created when `workspace_id`/`warehouse_snapshot_name` are set) or a `table_clone` taken in a pre-deploy step.

## PR checklist (put in `.github/pull_request_template.md`)

- [ ] Model has YAML with descriptions and key tests
- [ ] Compiled SQL reviewed for Fabric dialect (no ephemeral, nvarchar, LIMIT, nested CTEs)
- [ ] Grain stated; incremental strategy justified
- [ ] Slim CI green; row counts sanity-checked against dev
- [ ] Downstream Power BI impact noted (renamed/dropped columns)
