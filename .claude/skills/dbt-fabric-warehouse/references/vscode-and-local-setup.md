# VS Code and local development setup

## 1. Python environment (Windows PowerShell shown; bash equivalents are obvious)

```powershell
winget install Python.Python.3.12          # 3.10–3.12 are safe for dbt-fabric
winget install Microsoft.AzureCLI
cd <repo>
python -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install --upgrade pip
pip install -r requirements.txt            # from assets/requirements.txt
dbt --version                              # shows core + fabric adapter
az login --tenant <tenant-id>
dbt debug
```

`requirements.txt` pins `dbt-core` and `dbt-fabric` to the same minor version (they share a versioning scheme). Don't mix a 1.9 core with a 1.8 adapter.

No ODBC driver installation is needed with current `dbt-fabric`; if `dbt debug` complains about `pyodbc`/`libodbc`, the environment has an old adapter — `pip install -U dbt-fabric`.

## 2. VS Code extensions

| Extension | Why |
|---|---|
| `ms-python.python` | interpreter + venv activation |
| `innoverio.vscode-dbt-power-user` (dbt Power User) | model preview, lineage, go-to-ref, run/test buttons, auto-generate YAML. Uses dbt Core in the venv — works with `dbt-fabric` |
| `dorzey.vscode-sqlfluff` | lint on save with `tsql` dialect + dbt templater |
| `samuelcolvin.jinjahtml` or `wholroyd.jinja` | Jinja highlighting in `.sql` |
| `redhat.vscode-yaml` | YAML schema validation (point it at dbt's JSON schemas) |
| `eamodio.gitlens` | blame/history for model changes |
| `ms-mssql.mssql` | optional: run ad-hoc T-SQL against the warehouse with Entra auth |

The official dbt Labs extension (`dbtLabsInc.dbt`) targets the Fusion engine; Fabric support in Fusion was announced for 2026 but verify adapter support before switching — this skill assumes dbt Core + dbt Power User.

## 3. `.vscode/settings.json`

Template in `assets/.vscode/settings.json`. Key settings:
- `python.defaultInterpreterPath` → `.venv`
- `files.associations`: `*.sql` → `jinja-sql`
- `sqlfluff.dialect: tsql`, `sqlfluff.config` → `.sqlfluff`, `sqlfluff.linter.run: onSave`
- `dbt.dbtPythonPathOverride` for Power User if the venv isn't auto-detected
- `terminal.integrated.env.windows` with `FABRIC_SQL_HOST` etc. (non-secrets)

## 4. sqlfluff

`.sqlfluff` (in `assets/`) uses `dialect = tsql`, `templater = dbt`, lowercase keywords, 4-space indent, trailing commas, explicit aliases. The dbt templater needs `sqlfluff-templater-dbt` and a working profile, because it compiles models to lint them. Exclude `target/`, `dbt_packages/`, `macros/` (Jinja-heavy) via `.sqlfluffignore`.

Run manually: `sqlfluff lint models/` / `sqlfluff fix models/marts/`.

Known tsql-dialect gaps: it may flag `top (n)` with parentheses or `concat_ws` oddly; disable a rule per line with `-- noqa: LT01` rather than globally.

## 5. pre-commit

`.pre-commit-config.yaml` runs sqlfluff-lint, yaml checks, trailing whitespace, and (optionally) `dbt-checkpoint` hooks such as `check-model-has-description`, `check-model-has-tests`, `check-source-has-freshness`. Install with `pre-commit install`. CI runs the same hooks so nothing slips past a skipped local hook.

## 6. Daily loop

1. `git switch -c feat/<ticket>-<short-name>` from `main`.
2. Write/modify the model and its YAML.
3. `dbt compile -s <model>` → open `target/compiled/...` and eyeball the T-SQL (Power User's "Compiled SQL" panel does this inline).
4. `dbt run -s <model>` → `dbt test -s <model>`; for downstream impact `dbt build -s <model>+`.
5. Preview results with Power User's query panel or `mssql` extension against your `dev_<user>_*` schemas.
6. `pre-commit run --all-files`, commit, push, open PR. CI does a slim build with `--defer --state`.

## 7. Useful local-only files (all git-ignored)

- `~/.dbt/profiles.yml` — connection profiles
- `.env` — non-secret env vars
- `target/`, `logs/`, `dbt_packages/`
- `prod-artifacts/manifest.json` — downloaded from the last prod run to enable `--defer` locally (`dbt run -s state:modified+ --defer --state prod-artifacts`)

## 8. Windows-specific gotchas

- Long path errors from `dbt_packages` → enable long paths (`git config --system core.longpaths true`; Windows "Enable Win32 long paths" policy).
- Line endings: set `git config core.autocrlf input` and `.gitattributes` with `* text=auto eol=lf` so CI on Linux sees identical files.
- PowerShell execution policy may block `Activate.ps1` → `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`.
- Corporate proxies: Azure CLI and pip may need `HTTPS_PROXY`; the warehouse connection on 1433 must be allowed outbound.
