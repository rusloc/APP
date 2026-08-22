# profiles.yml and authentication for Fabric Warehouse

## Where the connection details come from

In the Fabric portal open the Warehouse → **Settings → SQL endpoint** (or the "Copy SQL connection string" button). The host looks like:

```
<guid>.datawarehouse.fabric.microsoft.com
```

`database` is the **warehouse item name** (case-sensitive). `workspace_id` is the GUID in the workspace URL.

## Authentication options (Entra ID only)

| `authentication:` | Who uses it | Needs |
|---|---|---|
| `CLI` | developers on their PC | `az login` (Azure CLI installed); the token is reused by the adapter |
| `ServicePrincipal` | GitHub Actions, schedulers | `tenant_id`, `client_id`, `client_secret`; SP added to workspace as Admin/Member; tenant setting "Service principals can use Fabric APIs" enabled |
| `auto` | mixed/dev convenience | tries environment → CLI → VS Code → interactive |
| `environment` | containers | `AZURE_CLIENT_ID`, `AZURE_TENANT_ID`, `AZURE_CLIENT_SECRET` env vars (azure-identity `EnvironmentCredential`) |
| `ActiveDirectoryInteractive` | Windows users without az cli | opens browser MFA prompt each new connection — annoying with threads > 1 |
| `ActiveDirectoryPassword` | legacy | avoid; breaks with MFA/conditional access |

SQL logins, Windows integrated auth and managed identity *of the local PC* are not options.

## Recommended profiles.yml (lives in `~/.dbt/profiles.yml`, never in the repo)

```yaml
my_dwh:                                  # must equal `profile:` in dbt_project.yml
  target: dev
  outputs:

    dev:
      type: fabric
      server: "{{ env_var('FABRIC_SQL_HOST') }}"
      port: 1433
      database: "{{ env_var('FABRIC_WAREHOUSE_DEV', 'dwh_dev') }}"
      schema: "dev_{{ env_var('USERNAME', env_var('USER', 'dev')) | lower }}"
      authentication: CLI
      threads: 4
      login_timeout: 30
      query_timeout: 0          # 0 = no timeout; set 30 only if debugging catalog-lock stalls
      encrypt: true
      trust_cert: false

    ci:
      type: fabric
      server: "{{ env_var('FABRIC_SQL_HOST') }}"
      port: 1433
      database: "{{ env_var('FABRIC_WAREHOUSE_CI') }}"
      schema: "ci_{{ env_var('GITHUB_RUN_ID', 'local') }}"
      authentication: ServicePrincipal
      tenant_id: "{{ env_var('AZURE_TENANT_ID') }}"
      client_id: "{{ env_var('AZURE_CLIENT_ID') }}"
      client_secret: "{{ env_var('AZURE_CLIENT_SECRET') }}"
      threads: 4
      login_timeout: 30

    prod:
      type: fabric
      server: "{{ env_var('FABRIC_SQL_HOST') }}"
      port: 1433
      database: "{{ env_var('FABRIC_WAREHOUSE_PROD') }}"
      schema: dbo
      authentication: ServicePrincipal
      tenant_id: "{{ env_var('AZURE_TENANT_ID') }}"
      client_id: "{{ env_var('AZURE_CLIENT_ID') }}"
      client_secret: "{{ env_var('AZURE_CLIENT_SECRET') }}"
      threads: 6
      login_timeout: 30
      workspace_id: "{{ env_var('FABRIC_WORKSPACE_ID', '') }}"          # optional: warehouse snapshots
      warehouse_snapshot_name: "{{ env_var('FABRIC_SNAPSHOT_NAME', '') }}"
```

Notes:
- Older docs and templates include `driver: 'ODBC Driver 18 for SQL Server'`. With current `dbt-fabric` (mssql-python based) the key is accepted but unnecessary; include it only if the user is on an adapter version that still requires pyodbc.
- `schema` in the profile is the *default* schema; with the `generate_schema_name` override in this skill it becomes the per-developer prefix in non-prod targets.
- Keep `threads` at 4–8. Fabric's catalog locks make 16 threads slower and cause "list_schema stalls".
- `env_var` with a default: `env_var('NAME', 'fallback')` — use defaults only for non-secrets.

## Local env vars on Windows (VS Code terminal)

Put non-secret values in a `.env` file at repo root (git-ignored) and load it with the `python-dotenv` extension or a VS Code `settings.json` `terminal.integrated.env.windows` block (template in `assets/.vscode/settings.json`). Secrets for the SP should not be on a developer PC at all — developers use `CLI` auth.

PowerShell one-off:
```powershell
$env:FABRIC_SQL_HOST = "<guid>.datawarehouse.fabric.microsoft.com"
az login --tenant <tenant-id>
dbt debug
```

## Permissions checklist

- Identity is **Admin** (or Member with "create items") on the Fabric workspace — the adapter creates schemas and tables and, with warehouse snapshots, items.
- Tenant admin has allowed service principals to use Fabric APIs and (if required) added the SP to a security group granted that right.
- For cross-warehouse `source()`/`ref()` the identity needs access to every referenced warehouse; all must be in the same region.
- The Fabric capacity must be running; a paused capacity returns login errors that look like auth failures.

## Verifying

```bash
dbt debug --target dev
```
Expected: "Connection test: OK". If it prints "Connection test: FAIL", see `troubleshooting.md` → *Connection*.

## dbt_project.yml flags that pair with the profile

```yaml
flags:
  cache_selected_only: true      # list only schemas used in this run (reduces catalog lock pressure)
  send_anonymous_usage_stats: false
  require_explicit_package_overrides_for_builtin_materializations: true
```
