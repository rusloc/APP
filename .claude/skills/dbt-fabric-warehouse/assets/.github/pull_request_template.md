## What
<!-- models added/changed, grain, why -->

## Checklist
- [ ] YAML with descriptions and key tests (unique/not_null on keys, relationships on FKs)
- [ ] Compiled SQL reviewed for Fabric dialect (no ephemeral, nvarchar, LIMIT, nested CTEs, dbt_utils)
- [ ] Materialization / incremental strategy justified
- [ ] Slim CI green; row counts sanity-checked in dev
- [ ] Downstream Power BI impact noted (renamed / dropped columns)
