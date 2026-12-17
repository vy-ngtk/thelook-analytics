-- Dev/CI: everything lands in your personal dataset with a suffix (dbt_vy_core).
-- Prod: custom schemas are used as-is (core, pricing).
{% macro generate_schema_name(custom_schema_name, node) -%}
    {%- if custom_schema_name is none -%}
        {{ target.dataset }}
    {%- elif target.name == 'prod' -%}
        {{ custom_schema_name | trim }}
    {%- else -%}
        {{ target.dataset }}_{{ custom_schema_name | trim }}
    {%- endif -%}
{%- endmacro %}
