# Anti-patterns catalogue — ISS-GF APP

> Codified recurring failure shapes. This is bug-class memory: the point is that the same mistake does not get made twice with the same surprise.
> Consult before reviewing code that touches a known anti-pattern's surface.

## How this works

- A failure worth remembering surfaces in a `.log/daily/` summary with a **candidate ID** `CAND-NNN`.
- **Promote to the catalogue on second sighting** — or on a single sighting if the cost was high enough to justify it by judgment.
- A promoted entry gets a permanent `AP-NNN` ID and never loses it, even if the underlying cause is later fixed at the tooling level. The catalogue is a record of what has actually bitten, not a list of currently-open risks.
- Entry format: **what it looks like** → **why it happens** → **what to do instead** → **how to detect it**.

## Catalogue

_(Empty. Nothing has bitten twice yet — this repo is 0 days old as of 2026-08-22.)_

## Candidates

_(None.)_

---

## Not anti-patterns — known Fabric constraints

These belong in the skill, not here. They are documented platform behaviour, not recurring mistakes, and duplicating them would set up a second copy that drifts:

- No `ephemeral` materialization · flat CTEs only · `TOP (n)` not `LIMIT`
- `varchar` / `datetime2(6)` only · no `nvarchar` / `datetime` / `money` / `text` / `xml`
- Case-sensitive binary collation (`Latin1_General_100_BIN2_UTF8`)
- No indexes, no IDENTITY, no enforced constraints
- `dbt_utils` unsupported — use `tsql_utils`

→ [`.claude/skills/dbt-fabric-warehouse/references/fabric-tsql-rules.md`](../../.claude/skills/dbt-fabric-warehouse/references/fabric-tsql-rules.md)

An entry earns a place in *this* file when a constraint above was known, documented, and violated anyway — because that is a pattern in how the work is being done, not a fact about the platform.
