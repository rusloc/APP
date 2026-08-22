{#- Operational macros for `dbt run-operation`. -#}

{#- Drop every schema created by a CI run: dbt run-operation drop_ci_schemas --target ci -#}
{% macro drop_ci_schemas(prefix=none) %}
    {%- set prefix = prefix or target.schema -%}
    {%- if target.name == 'prod' -%}
        {{ exceptions.raise_compiler_error("Refusing to drop schemas on prod target") }}
    {%- endif -%}
    {%- set q -%}
        select s.name
        from sys.schemas as s
        where s.name like '{{ prefix }}%'
    {%- endset -%}
    {%- set results = run_query(q) -%}
    {%- if execute -%}
        {%- for row in results.rows -%}
            {%- set schema_name = row[0] -%}
            {{ log("Dropping schema " ~ schema_name, info=true) }}
            {%- set drop_objects -%}
                declare @sql varchar(max) = '';
                select @sql = @sql + 'drop ' + case when o.type = 'V' then 'view' else 'table' end
                    + ' [{{ schema_name }}].[' + o.name + '];'
                from sys.objects as o
                inner join sys.schemas as s on s.schema_id = o.schema_id
                where s.name = '{{ schema_name }}' and o.type in ('U', 'V');
                exec(@sql);
                drop schema [{{ schema_name }}];
            {%- endset -%}
            {%- do run_query(drop_objects) -%}
        {%- endfor -%}
    {%- endif -%}
{% endmacro %}

{#- List schemas with object counts: dbt run-operation fabric_list_schemas -#}
{% macro fabric_list_schemas() %}
    {%- set q -%}
        select s.name as schema_name, count(o.object_id) as object_count
        from sys.schemas as s
        left join sys.objects as o on o.schema_id = s.schema_id and o.type in ('U', 'V')
        group by s.name
    {%- endset -%}
    {%- set results = run_query(q) -%}
    {%- if execute -%}
        {%- for row in results.rows -%}
            {{ log(row[0] ~ ": " ~ row[1], info=true) }}
        {%- endfor -%}
    {%- endif -%}
{% endmacro %}

{#- Refresh statistics on a model after a large load: post_hook="{{ update_stats(this) }}" -#}
{% macro update_stats(relation) -%}
    update statistics {{ relation }}
{%- endmacro %}
