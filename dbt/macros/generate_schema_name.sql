{#
  Build models in the schema they name (silver or gold), not dbt's default
  "<target schema>_<custom schema>". Terraform creates and grants exactly
  these schemas, so the names must match.
#}
{% macro generate_schema_name(custom_schema_name, node) -%}
    {{ custom_schema_name | trim if custom_schema_name else target.schema }}
{%- endmacro %}