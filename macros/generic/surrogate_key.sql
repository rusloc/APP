{#
    Surrogate key generator — dbt_utils-free.

    `dbt_utils.generate_surrogate_key` is unavailable against Fabric Warehouse,
    so this is the hand-rolled equivalent. Used by dim_product (A2) and
    dim_customer (A11).

        {{ surrogate_key(['customer_id', 'dbt_valid_from']) }}   as customer_key

    Three Fabric-specific decisions baked in:

    1. `isnull(...)` wraps the result. This is NOT defensive padding - a CTAS
       column is nullable unless the expression provably is not, and Fabric
       refuses `add constraint ... primary key ... not enforced` on a nullable
       column. `isnull()` is what makes the CTAS emit NOT NULL, which is what
       lets A2's post-hook succeed. Remove it and the PK hook fails.

    2. Each field is coalesced to a sentinel before hashing. Without it, a null
       anywhere collapses the whole concatenation to null, and every row with a
       null part collides on the same key.

    3. A '|' separator prevents the classic adjacency collision, where
       ('ab', 'c') and ('a', 'bc') would otherwise hash identically.

    hashbytes() accepts at most 8000 bytes of input; each field is capped at
    varchar(200), so this is safe up to 39 fields.
#}

{% macro surrogate_key(field_list) -%}

    {%- if field_list is string -%}
        {%- set field_list = [field_list] -%}
    {%- endif -%}

    {%- set casted = [] -%}
    {%- for field in field_list -%}
        {%- do casted.append(
            "coalesce(cast(" ~ field ~ " as varchar(200)), '_dbt_null_')"
        ) -%}
    {%- endfor -%}

    isnull(convert(varchar(64), hashbytes('SHA2_256', {{ casted | join(" + '|' + ") }}), 2), '_dbt_key_error_')

{%- endmacro %}
