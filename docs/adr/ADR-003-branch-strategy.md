# ADR-003 — `dev` is the branch the Fabric DEV workspace uses

- **Status:** Accepted
- **Date:** 2026-08-23
- **Deciders:** USER (Kirill Bezzubkin)
- **Amends:** the branch strategy in [`../architecture/environment-strategy.md`](../architecture/environment-strategy.md)

## Context

The repository was set up on 2026-08-22 with `develop` as the integration branch,
following the generic example in `fabric-git-setup-ai-guide.md` §33. Nothing was
connected to it at the time — the name was a convention borrowed from the guide,
not a constraint imposed by anything running.

On 2026-08-23 the Fabric dbt Job failed to download the project with error
`20407`. One of the two candidate causes was the `/` in the working branch name
`feature/scenario-a1` breaking Fabric's download URL. The branch was renamed to
`dev`, which both removed the slash and gave a short flat name.

The download problem turned out to be on the GitHub connection side, but by then
the dbt Job was configured against `dev`, the flow test had closed against `dev`,
and six views existed in `pub` built from it. The name in use and the name in the
documentation had diverged, across four documents.

A first draft of this ADR asserted that `develop` was a strict ancestor of `dev` and
could simply be deleted. **That was wrong**, and the check that disproved it is worth
recording:

```
55c0bc2 (origin/develop) Committing 3 items from workspace d97a25d9-…
$ git merge-base --is-ancestor origin/develop dev  →  NOT contained in dev
```

That commit message is Fabric's own. **The Fabric workspace Git connection was already
made, against `develop`**, and has committed three Fabric item definitions back to the
repository. `develop` therefore holds work that exists nowhere else, and the two
branches have genuinely diverged:

- `dev` — the dbt project: scenario A1, the dependency and `persist_docs` fixes, the docs.
- `develop` — the Fabric item definitions under `fabric/workspaces/data-platform/`.

Neither contains the other. This is the two-mechanism split of ADR-002 landing on two
different branches, which is precisely the failure mode this ADR exists to prevent.

## Decision

**`dev` is the canonical DEV integration branch.** The Fabric DEV workspace and the
Fabric dbt Job both target it.

```
feature/<short-description>
      ↓  Pull Request
    dev             ← Fabric DEV workspace + Fabric dbt Job sync here
      ↓  Pull Request / release
    main            ← promotion source
```

Three parts to that:

**1. `develop` is retired — but merged first, not deleted.** It carries three Fabric
item definitions that exist nowhere else. The migration is ordered and each step gates
the next:

1. `git merge origin/develop` into `dev`, bringing the item definitions across. No
   overlap is expected — `develop` only added files under
   `fabric/workspaces/data-platform/`.
2. Push `dev`.
3. In Fabric, switch the workspace's Git connection from `develop` to `dev`. Because
   step 1 put the same item definitions on `dev`, the workspace should report
   **Synced** with nothing to commit. If it reports changes, stop — the merge was
   incomplete.
4. Only then delete `develop`.

Doing step 4 before step 1 destroys the item definitions. Doing step 3 before step 1
makes Fabric see an empty Git folder and offer to delete the items from the workspace.

**2. `main` is unchanged.** It remains the default branch and the promotion source.
No substantial development happens directly on it (guide §33).

**3. The guide is not edited.** `fabric-git-setup-ai-guide.md` continues to say
`develop` in its examples. It is a vendored reference document and the layout
authority per ADR-002; rewriting it would fork it from its source. Read its
`develop` as the generic placeholder it is — this repository instantiates it as
`dev`.

## Alternatives considered

**Rename back to `develop` and re-point the Fabric job.** Rejected. It restores the
guide's literal wording at the cost of touching a Fabric connection that currently
works, to fix nothing but a name. The connection is the scarce, fragile thing here;
the documentation is cheap to change.

**Keep both — `dev` for the workspace, `develop` for PRs.** Rejected. Two integration
branches with no stated rule for which receives what is worse than either name alone.

**Leave the divergence undocumented and fix it later.** Rejected. Four documents
already named `develop` as load-bearing. A branch name that is wrong in the docs but
right in the portal is discovered by someone connecting a second workspace to the
wrong branch, months later.

## Consequences

- `develop` is **merged into `dev` first**, then deleted. Deleting it unmerged would
  destroy the only copy of three Fabric item definitions.
- **The Fabric workspace's Git connection must be switched to `dev`.** A workspace
  connects to exactly one branch; leaving it on `develop` after `develop` is gone
  breaks the connection.
- `chore/monorepo-alignment` (`50e4e46`) *is* an ancestor of `dev` and can be deleted
  outright — the check that failed for `develop` passes for it.
- **The workspace GUID is now known.** Fabric's commit message names it:
  `d97a25d9-c310-4386-9052-327f5ca1018d`. Confirm against the portal URL, then record
  it in `fabric-workspaces.md` as `FABRIC_WORKSPACE_ID` — it has been a `TODO` since
  2026-08-22.
- Six documents are amended to say `dev`: `environment-strategy.md`,
  `fabric-workspaces.md`, `fabric-git-integration.md`, `fabric-dbt-job.md`,
  `fabric/README.md`, `README.md`.
- **The DEV↔Git branch name is now load-bearing in two places, not one** — the Fabric
  dbt Job's source configuration *and* the pending Fabric workspace Git connection.
  Both must name `dev`. A workspace can connect to only one branch, permanently.
- This ADR settles the branch **name** only. It does not settle the DEV/TEST/PROD
  lifecycle — Option A vs Option B in `environment-strategy.md` remains open, and the
  PROD row in `fabric-workspaces.md` still names `main` pending that decision.
- Any future client scaffolded from this repo as a template inherits `dev`, not the
  guide's `develop`. Noted in the README's reuse section by implication; the branch
  name is one of the values to review when reusing.
