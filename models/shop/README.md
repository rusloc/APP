# `shop` domain — dbt-on-Fabric scenario kit

Working domain for the scenarios in [`scenarios.md`](../../scenarios.md). Reads the
raw landing zone, publishes to `pub`.

| | |
|---|---|
| Source schema | `raw` (6 tables, loaded by [`sql/migrations/001_init_raw_scenarios.sql`](../../sql/migrations/001_init_raw_scenarios.sql)) |
| Target schema | `pub` |
| Warehouse | `DWH` |
| Workspace | `NEW_APP_CI_CD_FLOW_TEST` |

Everything lands in one schema, `pub`. Layer separation is by model prefix
(`stg_` / `int_` / `dim_` / `fct_`), not by schema — this is a flow test, not a
production warehouse. `macros/utilities/generate_schema_name.sql` makes
`+schema: pub` resolve verbatim so the Fabric dbt Job cannot land models
somewhere else depending on what its connection defaults to.

## Implemented

### A1 — `view` staging layer with explicit casting ✅

Six views, 1:1 with the raw tables. Every column explicitly cast; text keys
normalised.

| Model | Grain | Rows (batch 1) |
|---|---|---|
| `stg_shop__customers` | customer | 40 |
| `stg_shop__products` | product | 15 |
| `stg_shop__orders` | *extract row*, not order | 152 |
| `stg_shop__order_lines` | order_id + line_no | 385 |
| `stg_shop__events` | *extract row*, not event | 364 |
| `stg_shop__fx_rates` | rate_date + currency | 84 |

**The A1 lesson.** `raw.customers.country_code` holds 9 distinct values because
5 of 40 rows are lowercase. After `upper(trim())` there are 6, matching
`country_codes.iso2`. Skip the normalisation and Fabric's
`Latin1_General_100_BIN2_UTF8` collation makes `'de' <> 'DE'` — the join does
not error, it just silently drops those customers and every downstream total is
quietly wrong. `assert_stg_shop__customers_country_normalised` fails the build
instead.

**Staging does not deduplicate.** `stg_shop__orders` and `stg_shop__events` are
1:1 with their extracts, so they carry the deliberate duplicate `order_id=1157`
and the 20 re-sent `event_id`s. Their `unique` tests are set to **`severity: warn`**
on purpose: the duplicates are curriculum, and the tests are there to tell you
the delta landed, not to break the build. They become error-severity on the
deduplicated `fct_orders` in A3.

## Not yet implemented

A2 (`dim_product` + `NOT ENFORCED` PK post-hook) onward. A2 is the natural next
step and the first one that materialises a **table** rather than a view.

## Running it

```bash
dbt deps
dbt debug
dbt build --selector scenario_a1
```

Validation query from the scenario:

```sql
select country_code, count(*) from pub.stg_shop__customers group by country_code;
-- expect 6 rows, all uppercase
```

Fabric dbt Job setup: [`docs/runbooks/fabric-dbt-job.md`](../../docs/runbooks/fabric-dbt-job.md).
