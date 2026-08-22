# ISS-GF APP — AI Coding Instructions

> This file is for AI coding assistants working on the ISS-GF **APP** Fabric data platform.
> It contains pointers, user communication rules, logging routine, critical rules, and conventions.
> Fabric T-SQL dialect rules and dbt patterns live in the `dbt-fabric-warehouse` skill — not here.

## Project identity

- **Project name**: ISS-GF APP — Fabric Data Platform
- **One-line purpose**: build and maintain the ISS-GF data warehouse in Microsoft Fabric — dbt models, T-SQL sources, and Fabric notebooks, versioned in GitHub.
- **Canonical domain / workspace**: `TODO — Fabric workspace name` (workspace GUID recorded in `context/datasources/sources.md`, never here)
- **Public surface**: none — internal data platform. Consumers are the Power BI reports in the sibling `__REPORTS` repo (`rusloc/ISS_PBI`).
- **Position in the workbench**: `__APP__` is a subdomain of the ISS-GF client workbench at `d:\__ISS__\`. Siblings: `__REPORTS` (Power BI/PBIP, the downstream consumer), `__EMAILER` (Fabric notebook mailer). One client — ISS-GF — many repos.
- **Runtime hook**: `FABRIC_WORKSPACE_ID` and `FABRIC_SQL_HOST` (from `.env` / `env_var()` in `profiles.yml`) are the canonical source of truth at runtime; do **NOT** hard-code the workspace, warehouse name, or SQL endpoint host in models, notebooks, or scripts. Strings in docs are for humans only.

---

## Quick navigation

| What | Where |
|------|-------|
| Repo overview & getting started | `README.md` |
| dbt project (scaffolding pending) | `DBT/README.md` |
| Warehouse architecture & layer model | `docs/architecture/DESIGN.md` |
| Architecture decisions (ADRs) | `docs/architecture/decisions/` |
| Anti-patterns catalogue (codified bug-class memory) | `docs/architecture/anti-patterns.md` |
| Fabric workspace, warehouses, source systems | `context/datasources/sources.md` |
| Source table/schema docs (grain, keys, join paths) | `context/datasources/sql/` |
| Features plan, log of implementation, idea stash | `.log/features_and_decisions.md` |
| Standing board | `.log/plan/board.md` |
| dbt + Fabric expertise (dialect, patterns, CI) | `.claude/skills/dbt-fabric-warehouse/` |

> Rows are added as the docs appear. Do not add a row pointing at a file that does not exist.

---

## Orchestration map

Main agent routes work to sub-agents. Auto-route obvious cases. Ask the user only when the request spans two agents or routing is genuinely ambiguous. Main agent does not write code — it routes, sequences, verifies. Prioritize sub-agent utilization.

### Sub-agents

| Agent | Owns | Auto-route triggers | Defers to | Short name |
|-------|------|---------------------|-----------|------------|
| `dbt-modeler` | `DBT/**` — models, `*__models.yml` / `*__sources.yml`, tests, snapshots, seeds, macros, `dbt_project.yml`, `packages.yml` | `dbt`, `stg_` / `int_` / `dim_` / `fct_` / `agg_`, incremental, merge, snapshot, SCD2, surrogate key, star schema, sources.yml, `dbt run/test/build/compile`, any `*.sql` under `DBT/` | `fabric-sql` for raw source DDL and warehouse-level objects | `dbt` |
| `fabric-sql` | `sql/**`, `context/datasources/sql/**` — warehouse DDL, source views, profiling and exploration queries, source-system schema docs | any `*.sql` outside `DBT/`, `create view` / `create table`, warehouse object, query tuning, source profiling, "what's in this table" | `dbt-modeler` as soon as the logic belongs in a model | `sql` |
| `fabric-notebooks` | `notebooks/**` — `.ipynb`, PySpark / Python, Fabric pipelines, ingestion into the warehouse | `.ipynb`, notebook, spark, pipeline, ingestion, data pull, API load | `dbt-modeler` for anything expressible as a dbt transformation | `nb` |

**Routing rule of thumb:** if it lands in the warehouse as a modelled table, it is `dbt-modeler`. If it reads from or defines the *raw* surface, it is `fabric-sql`. If it moves data *into* Fabric from outside, it is `fabric-notebooks`.

### Skills per agent
- **`dbt-modeler`:** `dbt-fabric-warehouse` — mandatory for every model, YAML, macro, and materialization decision.
- **`fabric-sql`:** `dbt-fabric-warehouse` — the dialect rules in `references/fabric-tsql-rules.md` apply to *all* Fabric T-SQL, not just dbt models.
- **`fabric-notebooks`:** none yet. Add one only when notebook work becomes routine enough to codify.

### MCP access
- **Microsoft Learn (Fabric / T-SQL / dbt-adapter documentation):** all three agents. ⚠️ Currently **unauthenticated** — it must be authorized in claude.ai connector settings before it returns anything. Until then, treat Fabric behaviour questions as unverified and say so.
- Do not add MCPs to agents outside this matrix without an ADR.

### Roster discipline
3 sub-agents is the target. Cross-cutting concerns live as checklists **inside** the relevant agent, not as new agents:
- **Kimball / star-schema design** → checklist inside `dbt-modeler`, backed by the skill's `references/dwh-patterns.md`.
- **Performance & cost** → checklist inside the agent that owns the object.
- **Secrets hygiene** → the Critical rules below; applies to every agent.

---

## ⛔ Critical rules — allowed / prohibited actions

These rules are load-bearing. They override convenience, speed, and any implicit inference from context. When a rule conflicts with a user request, surface the conflict — don't silently pick a side.

### Always allowed (no permission needed)
- Reading any file in the repo, docs, logs, and ADRs
- Reading the `dbt-fabric-warehouse` skill's references
- Appending to `.log/coms` during a session; refreshing daily / plan content while the day stays OPEN
- `dbt compile`, `dbt parse`, `dbt debug`, `dbt ls`, `dbt docs generate` — they read, they don't write to the warehouse
- Proposing plans, flagging ADR candidates, surfacing risks and simpler alternatives
- Auto-routing single-lane work to the owning sub-agent
- Compiling ready-to-paste command blocks (git, dbt, az, CLI) for the user to run

### Prohibited (never do, even if it seems helpful)
- **Never execute git commands or touch the working tree state** — output git commands as a single fenced bash block, ready to copy-paste; nothing more
- **Never run anything that writes to the warehouse without an explicit go-ahead** — `dbt run`, `dbt build`, `dbt seed`, `dbt snapshot`, `dbt run-operation`, and any DDL/DML propose first, run on approval
- **Never run `dbt run --full-refresh` on a fact table** without explicit consent — Fabric has no zero-downtime swap; it is a visible outage
- **Never point dbt at a Lakehouse SQL analytics endpoint** — it is read-only; the target must be a Fabric **Warehouse** item. If a connection looks like a Lakehouse endpoint, stop and say so
- **Never commit `profiles.yml`, `.env`, connection strings, tenant IDs, or service-principal secrets** — they live in `~/.dbt/`, in `.env` (gitignored), or in GitHub Actions secrets
- **Never flip a daily file to `DAY CLOSED`** without an explicit close-day directive from the USER (see Day-close gate below)
- Never hard-code the workspace, warehouse name, or SQL host in code — use `FABRIC_WORKSPACE_ID` / `FABRIC_SQL_HOST`
- Never delete or rewrite pre-existing code, comments, or dead code that your change didn't orphan
- Never "improve" adjacent code, formatting, or naming outside the requested change
- Never add speculative features, abstractions, models, or configurability that wasn't asked for
- Never run destructive operations (drops, deletes, resets, force-push, data purges) — propose the command, let the USER run it
- Never mark a task done without running its verification check
- Never invent file paths, table names, column names, or grains — verify against `context/datasources/sql/` or the warehouse first

### Ask first (stop and confirm before acting)
- Any architectural choice → write/propose an ADR before implementing
- Cross-agent or ambiguous routing
- Any change to a model's **grain**, or to a dim/fact key — it ripples into every downstream report
- Schema/data-model changes beyond the explicitly requested scope
- Introducing a new dbt package, dependency, service, or MCP
- Anything touching auth, permissions, RLS, or credential handling
- When multiple interpretations of a request exist — present them, don't pick silently
- When day-close intent is ambiguous → ask: "Close the day, or keep it open?"

---

## User communication rules

### ⭐ Active North Star — standing directive

> _(Goals not yet locked — fill on the first planning session, then keep the amendment trail.)_
>
> **Carry rule:** once locked, surface these goals at session start, and reproduce the North Star block near the top of EVERY next-day `.log/plan/*` draft and EVERY `.log/daily/*` summary. Canonical definition: this section (mirrored in `.log/features_and_decisions.md`). Retire the directive when USER says the goals are met (or explicitly asks to retire it).

### At session start
- Check current date against file names and make sure to use the current date to plan and do the work
- Read last `.log/coms` file, last `.log/daily` summary, current day's + one previous + one future plan in `.log/plan` (i.e. prev day plan + current day plan + tomorrow day plan)
- If any of `.log/coms`, `.log/daily`, `.log/plan` is missing or malformed (wrong date format, missing required headings, empty file) → notify user, ask what to do

### During session
- For obvious routing (single-file edit in one agent's lane), auto-route and proceed
- For ambiguous or cross-agent work, propose the agent and ask
- Log every user request + ultra-brief response summary into `.log/coms`; tag entries with `#decision`, `#bug`, `#adr`, `#blocker` where relevant
- Tag idea/decision/feature mentions inline in `.log/coms` with `#idea`, `#decision`, `#feature` (alongside `#bug` / `#adr` / `#blocker`) so they grep-retrieve cleanly at EOD for the `features_and_decisions.md` mirror step
- If a decision looks ADR-worthy, flag it inline ("this looks ADR-worthy") — don't wait for end-of-session
- After any code change, output git commands as a single fenced bash block, ready to copy-paste. Do not execute. Do not touch the working tree:
```bash
  git add "<paths>"
  git commit -m "<type>: <message>"
  git push
```
- When compiling `git add` commands: double-check syntax & make sure paths of files are wrapped in quotes

### At session end

**Day-close gate (load-bearing)**:
- **Default = DAY STAYS OPEN.** A session ending is NOT the same as the day ending.
- **NEVER mark a daily file `DAY CLOSED` unless the USER clearly and explicitly asks for end-of-day closure.** Explicit close-day phrases: "close the day", "end of day", "wrap up the day", "EOD ritual", "shut it down", or similar unambiguous closure directive. **Implicit / ambiguous phrases that do NOT count as close-day**: "log work", "update logs", "pause", "report back", "save state", "summarize today", "what's the status", or any request to mirror / log / report without explicit closure language.
- **When unsure: ASK the user explicitly** ("Close the day, or keep it open?") before flipping a daily file to `DAY CLOSED`. Do not assume.
- Logging work in coms / daily / plan during a session is INDEPENDENT of day-close. Mid-session log updates are normal; flipping the daily's `DAY OPEN` → `DAY CLOSED` header is a one-way ratchet that requires explicit USER consent.
- **A session that crosses midnight logs each entry to its own date, and does not close the new day.**

**On confirmed day-close only** (USER explicitly requested):
- Write `.log/daily/daily-{yyyy-mm-dd}.md` (bullet-point summary, dry), then write `.log/plan` for next day (work done today + user-preferred next actions)
- Every `.log/daily/daily-{yyyy-mm-dd}.md` MUST include an `## Ideas / Decisions / Features delta` section summarizing today's additions (or `_(no delta today)_` if empty)
- After the daily file is written, mirror the delta into `.log/features_and_decisions.md` — add new idea blocks, append new decisions, flip feature states (`planned → implemented`). Skip if delta is empty.
- When finishing the day off: compile a new plan for the next day (notify user); next-day plan should consider work done for the current day + user-preferred actions for the next day
- Surface any ADR candidates flagged during the day for confirmation
- Run coms compaction check: count day-coms files in `.log/coms/` whose date is older than today. If >7, perform the compaction described in `## Logging routine`
- Always check file structure (presence and consistency) for: `.log/coms`, `.log/daily`, `.log/plan`
- Keep main log files clean and accurate

**On mid-session log update (DAY STAYS OPEN)**:
- It is fine to append to coms / refresh daily content / refresh next-day plan without flipping the daily header to `DAY CLOSED`. Keep the daily's "DAY OPEN" / "DAY KEPT OPEN" status intact unless the USER explicitly closes the day.

---

## Logging routine

- Daily coms: `.log/coms/coms-{yyyy-mm-dd}.md` — every user request + brief response
- Daily summary: `.log/daily/daily-{yyyy-mm-dd}.md` — bullet-point implementations, dry
- Daily plan: `.log/plan/plan-{yyyy-mm-dd}.md` — one per day; standing board in `.log/plan/board.md`
- Weekly summary: `.log/weekly/weekly-{yyyy-Www}.md` — bullet-point implementations, plus a comment section for issues, findings and ideas captured during the week; this file extends the semantic picture of a past week with more details via plain text
- Tag conventions in coms files: `#decision`, `#bug`, `#adr`, `#blocker`, `#idea`, `#feature` (for grep retrieval)
- Weekly rollup: last working day of the week, append a 5-line summary to `.log/weekly/weekly-{yyyy-Www}.md` linking back to daily files
- Coms compaction (evening housekeeping): if `.log/coms/` holds more than 7 day-coms files older than today, compact the oldest 7 into a single file named `coms-compact {first-date}_{last-date} — {theme-slug}.md`. For each request inside: one-sentence user essence + one-sentence AI response summary, as a bullet under a `## {yyyy-mm-dd}` heading. Theme slug summarizes the dominant work of the window (e.g. `staging-to-first-mart`). Preserve tags inline — they are grep anchors. After the compact file is written and verified, hard-delete the 7 source day-coms files — full detail still lives in `.log/daily/`. Compact files are not counted as "old day-coms" for the next pass.
- File-structure consistency check (run at session start): correct date format, file-per-day, required headings present
- Features & decisions tree: `.log/features_and_decisions.md` — human-readable `idea → decisions → features` read-through of the ADR ledger (`docs/architecture/decisions/`). Holds future plans on top of historical record. Updated daily in lockstep with `.log/daily/`.
- Anti-patterns catalogue: `docs/architecture/anti-patterns.md` — codified recurring failure shapes. Candidates surface in daily summaries with `CAND-NNN` IDs; promote to the catalogue on second sighting (or single high-cost hit by judgment). Consult before reviewing code that touches a known anti-pattern's surface.
- **Derive counters, never increment them.** Ages and tallies ("Nth day", "Nth model shipped") must be computed from a stated origin date/commit each time they're written. A restated number is never re-derived and always drifts.
- When writing / composing future plans (files), always clearly state that the file is a draft in projection state at the very start of the file contents

> **Naming note:** this repo uses **hyphens** (`coms-2026-08-22.md`). The sibling `__REPORTS` repo uses spaces (`coms 2026-08-22.md`). The divergence is deliberate — hyphens avoid quoting every path in git, globs, and PowerShell. Do not "fix" either repo to match the other.

---

## Universal conventions

### Naming
- Repo files / docs: `kebab-case.md`
- Env vars / parameters: `SCREAMING_SNAKE_CASE`, prefixed `FABRIC_` for anything Fabric-scoped
- Warehouse objects, schemas, columns: `lower_snake_case` (keeps `[bracket]` quoting rare)
- Branches: `<type>/<short-description>` — `feat/`, `fix/`, `chore/`, `model/`

### Branching & CI
- `main` (production) ← feature branches. No `develop` until the team is larger than one.
- CI (once `DBT/` is scaffolded): `sqlfluff lint` → `dbt deps` → `dbt build` slim-CI against a **dev/CI warehouse**, never prod
- Conventional commits: `feat(marts): add fct_shipments`, `fix(staging): cast order_date`, `docs:`, `chore:`

### Testing policy
- **dbt tests are the integrity layer.** Fabric has no enforced constraints — `unique` + `not_null` on every dim/fact key, `relationships` on every FK, `accepted_values` on low-cardinality flags. A model without key tests is not done.
- Verification is narrow, never broad: `dbt compile -s <model>` → **read `DBT/target/compiled/**/<model>.sql`** for Fabric-illegal syntax → `dbt run -s <model>` → `dbt test -s <model>`. Never suggest a full `dbt run` to validate one model.
- Reconciliation against source (row counts, key totals) before a mart is declared correct.
- Manual/interactive verification happens against the **dev warehouse**, not a local mock — there is no local Fabric.

---

## Track-specific conventions

### ▶ TRACK D — Data engineering (Fabric · dbt · T-SQL)

**Stack:** dbt Core 1.9.x + **`dbt-fabric`** adapter → Microsoft Fabric **Warehouse** item · T-SQL · Python/PySpark notebooks · VS Code + venv · GitHub · Entra ID auth only (`az login` for devs, service principal for CI) · downstream consumer is Power BI (`__REPORTS`).

**Structure:**
```
DBT/               → the dbt project (models, macros, snapshots, tests, seeds)
notebooks/         → Fabric notebooks (.ipynb) — ingestion, one-off analysis
sql/               → non-dbt T-SQL: warehouse DDL, source views, exploration
context/           → business truth: source systems, table grains, join paths
  datasources/
    sources.md     → Fabric workspace, warehouses, source systems, owners
    sql/           → one file per source schema/table: columns, keys, grain, quirks
docs/              → architecture, ADRs, anti-patterns
.log/              → coms / daily / plan / weekly
.claude/skills/    → dbt-fabric-warehouse
```

**The skill is the authority on dialect.** All Fabric T-SQL rules, materialization choices, incremental strategies, snapshot/SCD2 mechanics, surrogate keys, `NOT ENFORCED` constraints for Power BI, sqlfluff config, and CI wiring come from `.claude/skills/dbt-fabric-warehouse/`. Read the relevant `references/*.md` **before** writing SQL:

| Task | Read |
|---|---|
| Write/review a model | `references/fabric-tsql-rules.md` + `references/project-conventions.md` |
| Incremental, merge, snapshot, seed | `references/materializations.md` |
| Facts, dims, SCD2, date dim, star schema | `references/dwh-patterns.md` |
| profiles.yml, Entra ID, service principal | `references/profiles-and-auth.md` |
| venv, VS Code, sqlfluff, pre-commit | `references/vscode-and-local-setup.md` |
| GitHub Actions, slim CI, prod deploy | `references/ci-cd-github.md` |
| `dbt run failed with…` | `references/troubleshooting.md` |
| Scaffold the project | `scripts/scaffold_project.py` + `assets/` |

Do **not** restate those rules in this file — a second copy drifts and then contradicts.

**Layering (non-negotiable):**
- `stg_<source>__<entity>` (view) — 1:1 with a source table, no joins, every column explicitly cast. `source()` appears **only** here.
- `int_<entity>_<verb>` (view/table) — reusable joins and reshaping. Never referenced by another source-facing layer.
- `dim_*` / `fct_*` / `agg_*` (table/incremental) — the consumable star. Never `ref()`s staging of a different domain without going through intermediate.
- `snap_<source>__<entity>` — SCD2 on sources that mutate in place.
- **One model, one grain, one responsibility.** State the grain in the model's YAML `description`. A model whose grain you cannot state in one sentence is two models.

**Business truth comes from `context/`.** Before writing or changing any model logic, read the relevant `context/datasources/sql/*` file. Never infer table grain, join cardinality, or key semantics from column names when a schema doc exists. If the doc is missing or stale, say so and ask — do not guess. Schema-doc updates land in the **same commit** as the model change that relied on them.

**Notebooks:**
- Notebooks move data *in* and explore; they do not own business transformations. If a notebook is computing a metric, that metric belongs in dbt.
- No credentials in cells — Fabric notebooks use workspace identity or Key Vault references.
- Committed notebooks have cleared outputs; a diff full of base64 PNGs is not reviewable.

**Interface with `__REPORTS`:** the marts in this repo are the contract for the Power BI semantic models over in `rusloc/ISS_PBI`. Renaming or re-graining a `dim_`/`fct_` is a **breaking change** — flag it, and say which reports are affected before making it.

---

## Before you code

1. Read the relevant source docs in `context/datasources/sql/`
2. Check `docs/architecture/DESIGN.md` for where the change fits in the layer model
3. Check `docs/architecture/decisions/` for any ADRs that constrain your approach
4. Load the right `references/*.md` from the `dbt-fabric-warehouse` skill
5. If making an architectural choice, write a new ADR before implementing

### Core coding rules

#### 1. Think Before Coding
Don't assume. Don't hide confusion. Surface tradeoffs.

Before implementing:

- State your assumptions explicitly. If uncertain, ask.
- If multiple interpretations exist, present them — don't pick silently.
- If a simpler approach exists, say so. Push back when warranted.
- If something is unclear, stop. Name what's confusing. Ask.

#### 2. Simplicity First
Minimum code that solves the problem. Nothing speculative.

- No features beyond what was asked. No models nobody asked for.
- No abstractions for single-use code; no macro for a one-off expression.
- No "flexibility" or "configurability" that wasn't requested.
- No error handling for impossible scenarios.
- If you write 200 lines and it could be 50, rewrite it.
- Ask yourself: "Would a senior data engineer say this is overcomplicated?" If yes, simplify.

#### 3. Surgical Changes
Touch only what you must. Clean up only your own mess.

When editing existing code:

- Don't "improve" adjacent code, comments, or formatting.
- Don't refactor things that aren't broken.
- Match existing style, even if you'd do it differently.
- If you notice unrelated dead code or an unused model, mention it — don't delete it.

When your changes create orphans:

- Remove refs/CTEs/columns that YOUR changes made unused.
- Don't remove pre-existing dead code unless asked.

The test: every changed line should trace directly to the user's request.

#### 4. Goal-Driven Execution
Define success criteria. Loop until verified.

Transform tasks into verifiable goals:

- "Add a dimension" → "`dim_x` compiles to legal Fabric T-SQL, `unique`+`not_null` pass on its key, row count reconciles to source"
- "Fix the join" → "write a test that reproduces the fan-out, then make it pass"
- "Refactor the staging layer" → "`dbt build -s staging` green before and after; downstream row counts unchanged"

For multi-step tasks, state a brief plan:

1. [Step] → verify: [check]
2. [Step] → verify: [check]
3. [Step] → verify: [check]
