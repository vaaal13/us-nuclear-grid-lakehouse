{#
  EIA's "Data Date" is the local date of the hour's start, so the hour that
  ends at local midnight belongs to the day before.
#}
{% macro local_date(hour_ending_utc, time_zone) -%}
    to_date(from_utc_timestamp({{ hour_ending_utc }} - interval 1 hour, {{ time_zone }}))
{%- endmacro %}

{#
  No US grid operator comes close to 200,000 MW (PJM, the largest, peaks
  around 165,000), so larger values are reporting errors. They are kept in
  bronze, blanked here and flagged.
#}
{% macro plausible_mw(column) -%}
    case when abs({{ column }}) <= 200000 then {{ column }} end
{%- endmacro %}

{% macro implausible_flag(column) -%}
    coalesce(abs({{ column }}) > 200000, false)
{%- endmacro %}