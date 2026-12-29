{#
  Build models in the schema they name (silver or gold), not dbt's default
  "<target schema>_<custom schema>". Terraform creates and grants exactly
  these schemas, so the names must match.

  The ci target is the exception: each pull request gets its own copies,
  named <target schema>_silver and _gold (e.g. ci_pr_12_silver), so CI never
  touches the real tables and two PRs never collide.
#}
{% macro generate_schema_name(custom_schema_name, node) -%}
    {%- set layer = custom_schema_name | trim if custom_schema_name else target.schema -%}
    {%- if target.name == 'ci' -%}
        {{ target.schema }}_{{ layer }}
    {%- else -%}
        {{ layer }}
    {%- endif -%}
{%- endmacro %}