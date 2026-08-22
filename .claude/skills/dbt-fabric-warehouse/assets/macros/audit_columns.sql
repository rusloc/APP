{#- Append to the final select of marts: {{ audit_columns() }} -#}
{% macro audit_columns() -%}
    cast(sysutcdatetime() as datetime2(6)) as dbt_loaded_at,
    cast('{{ invocation_id }}' as varchar(36)) as dbt_invocation_id
{%- endmacro %}
