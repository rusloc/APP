# ADR-004 — The remote publishes Fabric-consumable artifacts only

- **Status:** Accepted
- **Date:** 2026-08-23
- **Deciders:** USER (Kirill Bezzubkin)
- **Amends:** the "monorepo" premise of [ADR-002](ADR-002-monorepo-layout.md) — the *layout* stands, the *published surface* narrows

## Context

ADR-002 laid the repository out as a monorepo: the dbt project at the root, the
Fabric Git root at `fabric/workspaces/<key>/`, and alongside them the developer
SQL, automation scaffolding, documentation and session journal that the work
actually runs on. Everything was tracked. At the point this ADR is written that
is **78 tracked files, of which 35 are consumed by Fabric and 43 are not**.

The imbalance is not cosmetic. Two things follow from it:

- The remote reads as a documentation repository that happens to contain a dbt
  project. Someone opening `rusloc/APP` to find out what Fabric runs has to
  identify the 35 files that matter out of 78.
- The dev-process material — the `.log/` journal, the curriculum, the vendored
  research guide, the runbooks — is written for one developer working with an AI
  assistant. It is genuinely useful and genuinely private. Publishing it was never
  a decision; it was the default that came from initialising the repo with
  everything in one place.

The two Git mechanisms of ADR-002 define what "consumed by Fabric" means, and the
definition is narrower than "in the repo" but wider than "under `fabric/`":

| Mechanism | Consumes |
|---|---|
| Fabric **workspace** Git | `fabric/workspaces/<key>/` — item definitions, two-way sync |
| Fabric **dbt Job** | the dbt project at the **repository root** — one-way pull on execution |

**This is the trap in the request.** "Fabric artifacts only", read literally as
"only `fabric/`", removes `dbt_project.yml`, `models/` and `packages.yml` — and
the dbt Job fails on its next run, because ADR-002 deliberately put the dbt
project at the root so the job could pull it. The dbt project **is** a Fabric
artifact for this repository's purposes.

## Decision

**The remote carries what Fabric consumes, plus the record of why it is shaped
that way. Everything else stays on the developer's machine.**

Published — 35 files:

| What | Why it is published |
|---|---|
| `dbt_project.yml`, `packages.yml`, `selectors.yml` | pulled by the Fabric dbt Job |
| `models/**`, `macros/**`, `tests/**`, `seeds/`, `snapshots/`, `analyses/` | the dbt project the job executes |
| `fabric/workspaces/data-platform/` | the Fabric workspace Git root |
| `docs/adr/` | the decision record — the only prose that explains the layout |
| `sql/migrations/001_init_raw_scenarios.sql` | the sole definition of the `raw` landing zone |
| `README.md`, `.gitignore`, `.gitattributes` | repo identity and the rules above |

Local only — 43 files, unchanged on disk, removed from the remote:
`.log/`, `docs/architecture/`, `docs/runbooks/`, `docs/domains/`,
`docs/data-contracts/`, `scenarios.md`, `fabric-git-setup-ai-guide.md`,
`scripts/`, `config/`, `.github/`, `.vscode/`, the five boundary READMEs, and the
empty-folder `.gitkeep` markers under `sql/` and `scripts/`.

Three parts to the mechanism:

**1. `.gitignore` alone is insufficient and must not be relied on.** Ignore rules
have no effect on files already tracked. The change requires
`git rm -r --cached <paths>` — which removes the files from the repository while
leaving them on disk — followed by the `.gitignore` rules that stop them
returning. Adding the rules without the `rm` is a no-op that *looks* like it
worked.

**2. The ignore rules are explicit, never wildcarded.** `docs/*` with
`!docs/adr/`, `sql/*` with a re-include for `sql/migrations/*.sql`, and named
paths for the boundary READMEs. The repository has already been bitten once by a
broad rule — a bare `*.log` on 2026-08-22 silently hid the entire `.log/`
directory, because git's `*` matches the empty string. Guide §38's warning
applies with more force now: a wildcard that hides a required Fabric item file
under `fabric/` produces a workspace sync that deletes items.

**3. The ordering against ADR-003 is fixed.** `origin/develop` is merged into
`dev` and pushed **before** the untracking commit. Merging across a mass deletion
is where files come back from the dead; merging first makes the untracking a
clean, single, reviewable commit on top of a settled tree.

## Alternatives considered

**Move the dev-process material to a second private repository.** The honest
alternative, and better than local-only on every axis except effort — history,
backup, and machine portability all survive. Rejected for now as more machinery
than the current one-developer setup needs. **This remains the recommended
upgrade path** and should be revisited the moment a second machine or a second
person is involved.

**Keep everything and add a prominent README section.** Rejected. It addresses
the legibility half of the problem and none of the privacy half.

**Publish `docs/` in full, remove only `.log/`.** Rejected as a decision, though
it was offered. The runbooks and architecture notes carry tenant-shaped detail —
PAT scoping, workspace names, connection procedure — that has no reason to be on
a public remote. `docs/adr/` is the exception because a layout with no recorded
rationale decays into cargo cult within one client handover.

**Remove `docs/` entirely, including the ADRs.** Rejected. The ADRs are the only
files that explain why the repository root is a dbt project root, why
`fabric/workspaces/` exists, and which branch is load-bearing. Without them the
remote is a layout nobody can safely change.

## Consequences

- **The client-template goal of ADR-002 is substantially retired.** `README.md`'s
  "Reusing this as a template" section described a keep/change list over `docs/`,
  `config/`, `.github/` and `.vscode/` — none of which are published now.
  Scaffolding a new client becomes a local-filesystem copy, not a `git clone`.
  Recorded as a deliberate trade, not an oversight.
- **The planned GitHub Actions CI is foreclosed.** A workflow file cannot run from
  an untracked path. The `dbt deps → parse → compile` CI in
  `.log/features_and_decisions.md` moves from `planned` to `blocked on republishing
  .github/`. `CODEOWNERS` and the PR template stop functioning at the same moment.
- **Cross-document links break on GitHub.** [ADR-003](ADR-003-branch-strategy.md)
  links to `../architecture/environment-strategy.md`, and `dbt_project.yml:44`
  points at `docs/domains/README.md`. Both resolve locally and 404 on the remote.
  Not repaired in this change; the ADR ledger is internally consistent, and the
  dangling links are to files that exist for anyone who has the working copy.
- **Untracked is not backed up.** `.log/`, the runbooks and the architecture notes
  will exist on exactly one machine, with no history and no remote copy. This is
  the largest cost of the decision and the reason the second-repository
  alternative is recorded above rather than discarded.
- **`config/examples/profiles.yml.example` is no longer published**, so the only
  onboarding path for a local dbt connection is a file that must be transferred out
  of band. It contains no secrets; it is removed because it is scaffolding, not
  because it is sensitive.
- **The `.env.example` blocker becomes moot.** It was blocked by an overbroad
  `Read(**/.env*)` deny rule in `.claude/settings.json`; with `config/` unpublished
  there is nowhere for it to be useful on the remote. The deny rule is still
  overbroad and still worth fixing.
- **`sql/` keeps exactly one file.** The four sibling folders — `investigations`,
  `reconciliation`, `administration`, `scratch` — lose their `.gitkeep` markers and
  therefore disappear from the remote. They remain on disk. Any future migration
  intended to be published must be added under `sql/migrations/` with a `.sql`
  extension, or the ignore rules will hide it.
- **`.log/` untracking supersedes the open `CLAUDE.md` / `.claude/` question** on
  the board. That decision — ignore-only versus actually untrack — is now answered
  in the same direction as everything else here: untrack, keep locally.
