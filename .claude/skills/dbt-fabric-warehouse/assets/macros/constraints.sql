{#-
  Fabric supports PRIMARY KEY / UNIQUE / FOREIGN KEY only as NONCLUSTERED, NOT ENFORCED.
  They are metadata for Power BI relationship detection, not integrity. Use as post_hooks:
    post_hook=["{{ add_pk(this, 'customer_key') }}"]
    post_hook=["{{ add_fk(this, 'customer_key', ref('dim_customer'), 'customer_key') }}"]
-#}
{% macro add_pk(relation, column) -%}
    {%- set cname = 'pk_' ~ relation.identifier -%}
    if not exists (
        select 1 from sys.key_constraints as kc
        inner join sys.tables as t on t.object_id = kc.parent_object_id
        inner join sys.schemas as s on s.schema_id = t.schema_id
        where kc.name = '{{ cname }}' and s.name = '{{ relation.schema }}'
    )
    alter table {{ relation }} add constraint [{{ cname }}]
        primary key nonclustered ([{{ column }}]) not enforced
{%- endmacro %}

{% macro add_fk(relation, column, ref_relation, ref_column) -%}
    {%- set cname = 'fk_' ~ relation.identifier ~ '_' ~ column -%}
    if not exists (
        select 1 from sys.foreign_keys as fk
        inner join sys.tables as t on t.object_id = fk.parent_object_id
        inner join sys.schemas as s on s.schema_id = t.schema_id
        where fk.name = '{{ cname }}' and s.name = '{{ relation.schema }}'
    )
    alter table {{ relation }} add constraint [{{ cname }}]
        foreign key ([{{ column }}]) references {{ ref_relation }} ([{{ ref_column }}]) not enforced
{%- endmacro %}
