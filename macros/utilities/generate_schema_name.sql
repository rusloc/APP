{#
    Schema routing.

    dbt's default behaviour concatenates the profile schema with the model's
    custom schema, so `+schema: pub` under a profile whose schema is `pub` would
    produce `pub_pub`. That default exists to isolate developers; it gets in the
    way when the target schema is dictated by the platform (a Fabric dbt Job
    supplies its own connection and default schema, which we do not control).

    use_flat_schemas = true  (default)
        custom schema wins verbatim.  +schema: pub  ->  pub
        Predictable regardless of which profile ran the model. This is what the
        Fabric dbt Job needs.

    use_flat_schemas = false
        dbt's prefixing behaviour.    +schema: pub  ->  dev_kirill_pub
        Use this for local development in a shared warehouse so two developers
        cannot overwrite each other. Set it in profiles.yml or on the CLI:
            dbt run --vars '{use_flat_schemas: false}'

    Models with no custom schema always land in the profile's schema.
#}

{% macro generate_schema_name(custom_schema_name, node) -%}

    {%- set default_schema = target.schema -%}

    {%- if custom_schema_name is none -%}

        {{ default_schema }}

    {%- elif var('use_flat_schemas', true) -%}

        {{ custom_schema_name | trim }}

    {%- else -%}

        {{ default_schema }}_{{ custom_schema_name | trim }}

    {%- endif -%}

{%- endmacro %}
