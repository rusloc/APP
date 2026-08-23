{#
    Scenario B11 — clean up the tables left behind by `+store_failures: true`.

    dbt_project.yml sets `+store_failures: true` and `+schema: dbt_test_failures`,
    so every failing (or warning) test writes its offending rows to a real table
    in that schema. On Fabric those are CTAS tables: they are recreated per run
    but never dropped, so a renamed or deleted test leaves an orphan behind
    forever.

    Deliberately a run-operation, NOT an `on-run-end` hook. An on-run-end hook
    would execute inside every Fabric dbt Job run, including runs whose failure
    tables are the only evidence of what went wrong. Cleanup is a decision, not
    a side effect.

    Usage:
        dbt run-operation drop_test_failure_tables                 # dry run, lists only
        dbt run-operation drop_test_failure_tables --args '{dry_run: false}'

    Note: `generate_schema_name.sql` resolves `+schema: dbt_test_failures`
    verbatim while `use_flat_schemas` is true. With that var set to false the
    real schema is prefixed, so the schema name is resolved here rather than
    hard-coded.
#}

{% macro drop_test_failure_tables(dry_run=true) %}

    {%- set target_schema = generate_schema_name('dbt_test_failures', none) -%}

    {%- set find_tables %}
        select table_name
        from information_schema.tables
        where table_schema = '{{ target_schema }}'
          and table_type   = 'BASE TABLE'
    {%- endset %}

    {%- if execute -%}

        {%- set results = run_query(find_tables) -%}
        {%- set table_names = results.columns[0].values() -%}

        {%- if table_names | length == 0 -%}
            {{ log("No test-failure tables in [" ~ target_schema ~ "].", info=true) }}
        {%- else -%}

            {{ log(table_names | length ~ " test-failure table(s) in [" ~ target_schema ~ "]:", info=true) }}

            {%- for table_name in table_names %}
                {%- set fqn = '[' ~ target_schema ~ '].[' ~ table_name ~ ']' -%}

                {%- if dry_run -%}
                    {{ log("  would drop " ~ fqn, info=true) }}
                {%- else -%}
                    {%- do run_query('drop table if exists ' ~ fqn) -%}
                    {{ log("  dropped " ~ fqn, info=true) }}
                {%- endif -%}

            {%- endfor %}

            {%- if dry_run -%}
                {{ log("Dry run — nothing dropped. Re-run with --args '{dry_run: false}'.", info=true) }}
            {%- endif -%}

        {%- endif -%}

    {%- endif -%}

{% endmacro %}
