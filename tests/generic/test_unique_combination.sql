{#
    Scenario B10 — a dbt_utils-free composite-key uniqueness test.

    `dbt_utils.unique_combination_of_columns` is the usual tool for this, but
    dbt_utils is not usable against Fabric Warehouse, so the test is written by
    hand. The body is deliberately plain T-SQL: group by the key columns, keep
    the groups with more than one row. A test passes when it returns zero rows.

    Usage — MODEL level, not column level, because the key spans columns:

        models:
          - name: stg_shop__order_lines
            tests:
              - unique_combination:
                  combination_of_columns: [order_id, line_no]

    Fabric notes:
      - no LIMIT / TOP needed; the test wrapper counts rows itself
      - column names are interpolated, not parameterised, so they must be
        identifiers from the model — never user input
#}

{% test unique_combination(model, combination_of_columns) %}

{%- if combination_of_columns is string -%}
    {%- set combination_of_columns = [combination_of_columns] -%}
{%- endif -%}

{%- set column_list = combination_of_columns | join(', ') -%}

with validation as (

    select
         {{ column_list }}
        ,count(*) as duplicate_row_count
    from {{ model }}
    group by {{ column_list }}
    having count(*) > 1

)

select * from validation

{% endtest %}
