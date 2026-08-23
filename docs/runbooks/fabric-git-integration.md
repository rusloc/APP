# Runbook — connect the Fabric DEV workspace to GitHub

Wiring **mechanism 1** of the two described in
[`../architecture/DESIGN.md`](../architecture/DESIGN.md): Fabric Workspace Git
integration, which two-way-syncs *Fabric item definitions* between the workspace
and `fabric/workspaces/data-platform/` in this repo.

It does **not** deliver dbt models to anything. The dbt project is pulled
separately by the dbt Job — that is mechanism 2, and it lives in
[`fabric-dbt-job.md`](fabric-dbt-job.md). A file being in Git does not mean
Fabric executes it.

| | |
|---|---|
| Fabric workspace | `NEW_APP_CI_CD_FLOW_TEST` (DEV) |
| Repository | `rusloc/APP` |
| Branch | `dev` |
| Git folder | `fabric/workspaces/data-platform` |
| Provider | GitHub (cloud) |

That row is the canonical one in
[`../architecture/fabric-workspaces.md`](../architecture/fabric-workspaces.md#git-connections).
If you change anything here, change it there too.

Scope: DEV only. The PROD path depends on the still-open Option A / Option B
decision in [`../architecture/environment-strategy.md`](../architecture/environment-strategy.md).

---

## 1. Prerequisites — tenant switches

Admin portal → **Tenant settings**. All four must be on for the org or for a
security group containing you:

| Switch | Needed for |
|---|---|
| **Users can create Fabric items** | creating any non-Power-BI item |
| **Users can synchronize workspace items with their Git repositories** | Git integration at all |
| **Users can synchronize workspace items with GitHub repositories** | GitHub specifically — separate from the switch above |
| **Create workspaces** | only if you will branch out to a new workspace |

A tenant admin, capacity admin, or workspace admin can flip these depending on
how the tenant delegates settings.

A **Fabric capacity** (F-SKU or trial) is also required. A Power BI Premium
capacity works but only carries Power BI items.

## 2. Prerequisites — the GitHub personal access token

Fabric authenticates to GitHub as *you*, using a PAT you paste into the portal.
This is the piece nothing else in the repo documented.

### Fine-grained token — use this one

Create at `https://github.com/settings/personal-access-tokens/new`:

| Field | Value |
|---|---|
| Token name | e.g. `fabric-dev-app` — name it so its purpose is obvious in a token list |
| Resource owner | `rusloc` |
| Repository access | **Only select repositories** → `APP` |
| Repository permissions | **Contents: Read and write** |
| Everything else | leave at **No access** |

**Why `Contents` alone is enough.** Fabric reads and writes files inside the
connected Git folder and creates commits. That is all `Contents` covers, and it
is all Fabric does. It never opens issues, never touches Actions, never changes
repo settings. Granting more widens the blast radius of a leaked token for no
functional gain.

### Classic token — fallback only

If the org blocks fine-grained tokens: create at
`https://github.com/settings/tokens/new` with the **`repo`** scope.

It works, and it is worse: `repo` is org-wide and all-repositories. A classic
token that leaks reaches every repository you can see, not just `APP`. Prefer
fine-grained; fall back only under an org policy.

### Token hygiene — the three things that actually bite

1. **Expiry is a scheduled outage.** When the token lapses, commit and update
   stop working — usually with an auth error that reads like a permissions
   problem, not an expiry. Record the expiry date in
   [`../architecture/fabric-workspaces.md`](../architecture/fabric-workspaces.md)
   and set a calendar reminder ahead of it.
2. **The connection is bound to the person who authorised it.** It is not a
   workspace-level service credential. If that account is disabled or leaves the
   org, the connection breaks. Record the owner alongside the expiry.
3. **The token is a secret and has exactly one destination: the Fabric portal.**
   Never `.env`, never a config file, never a commit — `.env` and `.env.*` are
   gitignored (with `!.env.example`) precisely so this stays true. Before any
   commit, run the secret check in guide §46.

## 3. Prerequisites — Fabric permissions

| Action | Required |
|---|---|
| Connect a workspace to Git | Workspace **Admin** |
| Disconnect a workspace from Git | Workspace **Admin** |
| Commit changes / update from Git | Contributor or above, **plus** write access to the items involved |
| Switch branch / checkout new branch | Workspace **Admin** by default |

Branch switching can be delegated: a workspace admin can enable
**Allow users with at least Contributor role to change Git branch** in workspace
settings. It is per-workspace, requires an active Git connection, and does not
loosen who may connect or disconnect — those stay Admin-only.

Your GitHub permissions and your Fabric permissions are checked independently.
Both have to be sufficient; a failure in either surfaces as the same unhelpful
error.

## 4. Connect the workspace

Sign in to Fabric, open `NEW_APP_CI_CD_FLOW_TEST`, then:

1. **Workspace settings** → **Git integration**.
2. Select **GitHub** as the provider.
3. **Add account** (first time), and provide:
   - *Display name* — must be unique per GitHub user.
   - *Personal access token* — the token from §2.
   - *Repository URL* — optional for github.com. Leave it blank to allow
     connecting to any repo you can access; enter
     `https://github.com/rusloc/APP` to lock this account to that repo only.
     Locking it is the tighter choice, and it auto-fills the URL in the next step.
4. **Connect**, then specify:
   - *Repository URL* — `https://github.com/rusloc/APP` (pre-filled if you scoped
     the token above).
   - *Branch* — `dev` ([ADR-003](../adr/ADR-003-branch-strategy.md)). **One branch
     at a time**, permanently, for this workspace.
   - *Folder* — `fabric/workspaces/data-platform`. **One folder at a time.**
5. **Connect and sync**.

### Three things to get right at this step

**The folder string must match ADR-002 exactly.** `fabric/workspaces/data-platform`
— that path is the Fabric Git root fixed by
[`../adr/ADR-002-monorepo-layout.md`](../adr/ADR-002-monorepo-layout.md). Once the
workspace is connected, **do not rename it** (guide §49): the connection is
keyed on the path, and renaming breaks it. A typo here is the single most
expensive mistake available in this runbook, and it fails quietly — Fabric will
happily create the folder you typed.

**The initial sync will ask you which direction to go.** During the first sync,
if one side is empty its content is copied from the other. If *both* have
content you are asked to choose. Today Git has only a `.gitkeep` under
`fabric/workspaces/data-platform/` and the workspace has whatever items you
have created — so you will likely get the prompt. Choose **workspace → Git**:
Fabric is the authoring surface for item definitions, and the repo currently
holds no item definitions to preserve. `fabric/README.md` states this as a
standing rule — items are created in Fabric first, then committed.

**Never hand-author item definitions in the repo.** Create in Fabric, configure
in Fabric, commit, then pull and inspect.

## 5. First commit

1. In the workspace, open the **Source control** panel (the icon carries a badge
   with the uncommitted-change count).
2. Select **Changes**. Each changed item is marked *new*, *modified*, *conflict*,
   *same change*, or *deleted*.
3. Select the items, add a comment, **Commit**.

Items move from **Uncommitted** to **Synced**.

What lands in the repo, per item: a directory named `{display name}.{type}` —
so a dbt Job called `shop-daily` becomes `shop-daily.DataBuildToolJob/` —
containing the item's definition files plus a `.platform` system file:

```json
{
    "version": "2.0",
    "$schema": "https://developer.microsoft.com/json-schemas/fabric/platform/platformProperties.json",
    "config": { "logicalId": "..." },
    "metadata": { "type": "...", "displayName": "..." }
}
```

The `logicalId` is what links the workspace item to its Git representation
across renames and across workspaces. **Never edit it, and never edit `type`**
— `type` is case-sensitive. Validate definitions against guide §45.

Line endings are already handled: `.gitattributes` sets `fabric/** -text` and
pins `**/.platform -text`, because a sibling repo lost a whole report to a
3-byte BOM on 2026-08-12. Do not relax those rules.

## 6. Update the workspace from Git

When someone commits to `dev` — a merged PR, or another workspace synced to
the same branch — the workspace shows a notification.

**Source control** → **Updates** → **Update all** → confirm.

This pulls item-definition changes into live workspace items. It does not touch
the dbt project at the repo root; the dbt Job pulls that itself, on its own
schedule.

## 7. Verify

After the first commit, locally:

```bash
git fetch origin dev
git log --oneline origin/dev -3              # Fabric's commit should be there
git diff --name-status HEAD origin/dev
```

Checklist:

- [ ] `fabric/workspaces/data-platform/` contains at least one `*.<Type>/` directory
- [ ] each such directory has a `.platform` file
- [ ] nothing appeared outside `fabric/workspaces/data-platform/`
- [ ] no `.platform` file is orphaned (a `.platform` with no sibling definition files)
- [ ] no deletions you did not expect, and no secrets (guide §42, §46)
- [ ] the workspace's Source control panel reports **Synced**

## 8. Troubleshooting

| Symptom | Cause |
|---|---|
| Git integration section missing from workspace settings | A tenant switch is off — check the GitHub-specific one separately from the general one |
| Cannot connect; the option is greyed out | You are not a workspace **Admin** |
| Auth failure that reads like a permissions problem | PAT expired, or fine-grained token lacks **Contents: Read and write** |
| Auth works, but the repo is not selectable | Token is scoped to a different repository, or resource owner is your user rather than `rusloc` |
| Fabric created a new folder in the repo | The *Folder* field was mistyped — disconnect, delete the stray folder, reconnect with the exact path |
| Some items never appear in the Source control panel | Their type is not Git-supported. Unsupported items are ignored — not synced, not deleted, and not committable |
| Commit succeeds, repo unchanged | You committed to a different branch than you are looking at; the workspace is pinned to `dev` |
| Item name in Git stopped matching the workspace | The directory was renamed by hand. Names sync automatically only until someone does that |

## Related

- [`fabric-dbt-job.md`](fabric-dbt-job.md) — mechanism 2: the dbt Job pulling the project from the repo root
- [`../architecture/fabric-workspaces.md`](../architecture/fabric-workspaces.md) — connection registry; record the PAT owner and expiry there
- [`../architecture/DESIGN.md`](../architecture/DESIGN.md) — the two-mechanism split
- [`../adr/ADR-002-monorepo-layout.md`](../adr/ADR-002-monorepo-layout.md) — why the Git root is `fabric/workspaces/<key>/`
- `fabric-git-setup-ai-guide.md` §1.1 (workspace Git), §42 (Git validation), §45 (definition validation), §46 (secrets), §49 (adding a workspace)

Microsoft references for the steps above:
[Get started with Git integration](https://learn.microsoft.com/en-us/fabric/cicd/git-integration/git-get-started) ·
[Supported items](https://learn.microsoft.com/en-us/fabric/cicd/git-integration/intro-to-git-integration#supported-items) ·
[Git source code format](https://learn.microsoft.com/en-us/fabric/cicd/git-integration/source-code-format)
