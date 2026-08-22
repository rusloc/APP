<!-- guide §56 -->

## What changed

<!-- One or two sentences. -->

## Scope

- **Domain(s):**
- **Fabric workspace(s):**

## Impact checklist

- [ ] **Fabric sync required?** — does a workspace need to pull from Git after merge?
- [ ] **Warehouse schema change?** — does a `.Warehouse` database project change?
- [ ] **dbt full-refresh required?** — does an incremental model's logic or grain change?
- [ ] **Downstream semantic models / reports affected?** — name them if so.
- [ ] **Breaking change to a mart?** — a rename or re-grain of a `dim_`/`fct_` is a
      contract change for every downstream consumer. List the affected reports.

## Validation

<!-- What you actually ran. Not what you intended to run. -->

- [ ] `dbt deps`
- [ ] `dbt parse`
- [ ] `dbt compile` — compiled T-SQL inspected for Fabric-illegal syntax
- [ ] `dbt build --selector <name>` against a safe dev/CI target
- [ ] SQL database project builds (if a `.Warehouse` item changed)
- [ ] `git diff --name-status` reviewed — no unexpected deletions, no `.platform` removed

## Notes

<!-- Anything needing Fabric portal confirmation, or left unresolved. -->
