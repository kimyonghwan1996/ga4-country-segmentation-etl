-- Use the layer's schema name as-is (ga4_raw), not dbt's default <target>_<custom> (ga4_mart_ga4_raw).
{% macro generate_schema_name(custom_schema_name, node) -%}
  {{ custom_schema_name | trim if custom_schema_name else target.schema }}
{%- endmacro %}
