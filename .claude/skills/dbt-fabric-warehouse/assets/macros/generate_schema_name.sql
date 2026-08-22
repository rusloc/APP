{#-
  prod  -> custom schema exactly as configured (staging, marts, ...)
  other -> <target.schema>_<custom schema>   e.g. dev_jdoe_marts, ci_123456_marts
  Models without a custom schema land in target.schema.
-#}
{% macro generate_schema_name(custom_schema_name, node) -%}
    {%- set default_schema = target.schema -%}
    {%- if custom_schema_name is none -%}
        {{ default_schema }}
    {%- elif target.name == 'prod' -%}
        {{ custom_schema_name | trim }}
    {%- else -%}
        {{ default_schema }}_{{ custom_schema_name | trim }}
    {%- endif -%}
{%- endmacro %}
