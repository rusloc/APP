# Weekly — 2026-W34 (2026-08-17 → 2026-08-23)

Project origin falls inside this week: first commit `9841252` on 2026-08-22. Two working days.

## Summary

- **2026-08-22** — [daily](../daily/daily-2026-08-22.md) · Repo initialized from a 6-byte stub: CLAUDE.md instantiated for Track D, three sub-agents, `.log/` tree, first `.gitignore`. Then realigned wholesale to fabric-git-setup guide v2 (ADR-002): dbt project moved to the **repository root**, `fabric/workspaces/data-platform/` created as the Fabric Git root, models reorganised **domain-first**, `context/` folded into `docs/`. Scenario kit landed — `sql/migrations/001_init_raw_scenarios.sql` (6 `raw` tables, run by USER against `DWH`) and scenario **A1** (6 staging views, 28 tests, 3 singular tests).
- **2026-08-23** — [daily](../daily/daily-2026-08-23.md) · Two Fabric↔GitHub runbooks written, PAT and permissions documented for the first time. Three sequential failures diagnosed and cleared — `20407` GitHub download, `20450` `dbt deps` exit 2, and `alter_relation_comment` — after which **the flow test closed**: `local → GitHub → Fabric dbt Job → DWH`, six `stg_shop__*` views created in `pub`. Working branch renamed `feature/scenario-a1` → `dev`.

## The week in one line

Greenfield to a working `local → GitHub → Fabric dbt Job → warehouse` loop in two days, with scenario A1 executing for real.

## Issues, findings and ideas

**Every blocker this week was a repo bug, not a Fabric bug.** All three of Sunday's failures were configuration that had never been executed even once and therefore read as authoritative while being wrong:

- `packages.yml` pinned `tsql_utils` to `[">=0.11.0", "<1.0.0"]` — **no 0.11.x has ever been published**. Hub goes 0.9.0 → 0.10.0 → 1.0.0. Undetected because `dbt deps` had never run: no lock file, no `dbt_packages/`, no local dbt.
- `dbt_project.yml` enabled `+persist_docs` project-wide. dbt-fabric implements neither `alter_relation_comment` nor `alter_column_comment`, so every model with a description **hard-errored** after its view was created. `PASS=0 ERROR=6 SKIP=28`.
- Both are the same shape, which is why the anti-pattern is now due for promotion: *config nobody has executed, sitting in the repo looking authoritative*. Reading cannot catch it. Only running can.

**The skill's own scaffold is a source of infection.** `+persist_docs` came verbatim from `.claude/skills/dbt-fabric-warehouse/assets/dbt_project.yml:31`. Given the stated goal of reusing this repo as a client template, a bug in the template is a bug in every future project. Same category as the seven guide-vs-skill conflicts found on the 22nd.

**`scenarios.md` B4 has a wrong answer.** It predicts `+persist_docs` descriptions are "silently not persisted". They are not — it is a hard error that kills the model and skips everything downstream. B4 belongs in Part C (expected-failure drills).

**Fabric's error codes are opaque and undocumented.** `20407` and `20450` appear nowhere on Microsoft Learn or in public discussion. Both had to be diagnosed by elimination against the repo's own state. Worth expecting: the error text names a stage, not a cause.

**GitHub returns 404, not 403, for a token that cannot see a private repo.** This makes "the branch does not exist" and "your token lacks access" indistinguishable from the client side, and it is why the `20407` diagnosis needed a control test rather than a reading of the message.

**Documentation gap, now partly closed.** Microsoft documents the dbt Job's adapter/profile surface but publishes nothing about its Git source-control fields, despite GitHub-hosted dbt Jobs being announced at FabCon in March 2026. The runbooks record that boundary explicitly rather than papering over it.

## Open at week end

- Fabric **workspace** Git connection (mechanism 1) is **made, but against `develop`** — corrected late on the 23rd after comparing the git tree against the commits actually run. `origin/develop` sits at `55c0bc2` ("Committing 3 items from workspace d97a25d9-…"), Fabric's own commit format, and is **not** contained in `dev`. Three item definitions exist only there. Ordered migration in ADR-003.
- `dev` vs `develop` — **resolved by ADR-003**; `dev` is the DEV branch and six documents were amended. `develop` still exists on the remote and cannot be deleted until the merge above is done.
- Option A/B lifecycle undecided since 2026-08-22.
- Workspace GUID, SQL endpoint host, tenant id, service principal all `TODO`; `dbt debug` blocked.
- Local dbt still not installed — Python 3.10 present, `dbt-fabric` needs 3.11+.
- Two dbt 1.11 deprecations queued in `_shop__models.yml`.
- North Star goals not locked.
