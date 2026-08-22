# Data contracts — source table documentation

> One file per source schema/table: `<schema>.<table>.md`.
> **This is the single seam for technical truth about what the data actually contains.**
>
> Technical truth — grain, keys, join paths, quirks — lives here.
> Business truth — what the entities mean, how KPIs are defined — lives in
> [`../domains/`](../domains/).

## Why this exists

Before writing or changing any model logic, read the file for the tables involved. Never infer grain, join cardinality, or key semantics from column names when a doc exists — column names lie, and the failure is silent. If a doc is missing or stale, say so and ask. Do not guess.

Schema-doc updates land in the **same commit** as the model change that relied on them. A doc that trails the model it describes is worse than no doc, because it is still trusted.

**Verify before you write.** Every claim here should be backed by a profiling query against the warehouse, not by assumption. A confidently wrong grain will be believed by every model built on top of it. Mark anything unverified as unverified.

## Status

_(Empty — no source systems documented yet. First one lands once the Fabric workspace details in [`../architecture/fabric-workspaces.md`](../architecture/fabric-workspaces.md) are filled in.)_

## Template

```markdown
# <schema>.<table>

- **System:** <source system>
- **Grain:** one row per <what>.          ← verified by: <query / date>
- **Volume:** ~<rows>, growing <rate>
- **Loaded by:** <notebook / pipeline>, <frequency>
- **Mutates in place?** yes/no  → if yes, this is a snapshot (SCD2) candidate
- **Soft deletes?** <column> / none

## Columns

| Column | Type | Null | Meaning | Notes |
|---|---|---|---|---|

## Keys

- **Natural key:** <columns> — verified unique? yes/no
- **Candidate uniques:** <columns>
- **Usually-but-not-always unique:** <columns> ← the ones that cause fan-out

## Join paths

| To | On | Cardinality | Notes |
|---|---|---|---|

## Quirks

- <encoding, timezone, duplicate conditions, columns that lie, historical data changes,
   values that mean something different before/after a date>
```

## What to be careful about on Fabric

- **Case sensitivity.** Warehouse collation is `Latin1_General_100_BIN2_UTF8`. `'ABC'` and `'abc'` are different keys. If a source mixes case in a key column, record it here — it determines whether joins need `upper(trim(...))` normalization, and a missed one drops rows silently with no error.
- **Types.** Note where the source uses `nvarchar`, `datetime`, or `money` — those cannot persist in a Fabric warehouse and must be cast in staging.
- **Trailing whitespace** in key columns. Binary collation does not forgive it.
