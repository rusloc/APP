{#-
  Deterministic MD5 surrogate key as 32-char hex. Nulls become '^^' so null != ''.
  Usage: {{ surrogate_key(['customer_id']) }}  or  {{ surrogate_key(['order_id', 'line_no']) }}
  For the unknown member use: {{ unknown_key() }}
-#}
{% macro surrogate_key(columns) -%}
convert(char(32), hashbytes('MD5', concat_ws('|',
    {%- for col in columns %}
    coalesce(cast({{ col }} as varchar(8000)), '^^')
    {%- if not loop.last %},{% endif %}
    {%- endfor %}
)), 2)
{%- endmacro %}

{% macro unknown_key() -%}
'00000000000000000000000000000000'
{%- endmacro %}
