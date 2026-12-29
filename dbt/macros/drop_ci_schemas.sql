{#
  Drops one pull request's schemas when it closes:
    dbt run-operation drop_ci_schemas --target ci
  Refuses to run on any other target, so it can't drop real schemas.
#}
{% macro drop_ci_schemas() %}
    {% if target.name != 'ci' %}
        {{ exceptions.raise_compiler_error("drop_ci_schemas only runs on the ci target") }}
    {% endif %}
    {% for layer in ['silver', 'gold'] %}
        {% set schema = target.schema ~ '_' ~ layer %}
        {% do run_query('drop schema if exists ' ~ target.database ~ '.' ~ schema ~ ' cascade') %}
        {% do log('Dropped ' ~ target.database ~ '.' ~ schema, info=true) %}
    {% endfor %}
{% endmacro %}