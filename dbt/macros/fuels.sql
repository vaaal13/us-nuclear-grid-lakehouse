{#
  EIA fuel codes. Some codes have had two names over time, so names are set
  here once. The *NB codes are wind or solar with a battery on site.
#}
{% macro fuel_name(code) -%}
    case {{ code }}
        when 'NUC' then 'Nuclear'
        when 'NG' then 'Natural gas'
        when 'COL' then 'Coal'
        when 'OIL' then 'Petroleum'
        when 'WAT' then 'Hydro'
        when 'PS' then 'Pumped storage'
        when 'WND' then 'Wind'
        when 'WNB' then 'Wind with battery'
        when 'SUN' then 'Solar'
        when 'SNB' then 'Solar with battery'
        when 'BAT' then 'Battery storage'
        when 'GEO' then 'Geothermal'
        when 'OES' then 'Other energy storage'
        when 'OTH' then 'Other'
        when 'UES' then 'Unknown energy storage'
        when 'UNK' then 'Unknown'
    end
{%- endmacro %}

{% macro fuel_group(code) -%}
    case
        when {{ code }} = 'NUC' then 'Nuclear'
        when {{ code }} = 'NG' then 'Gas'
        when {{ code }} = 'COL' then 'Coal'
        when {{ code }} = 'WAT' then 'Hydro'
        when {{ code }} in ('WND', 'WNB') then 'Wind'
        when {{ code }} in ('SUN', 'SNB') then 'Solar'
        when {{ code }} in ('BAT', 'PS', 'OES', 'UES') then 'Storage'
        else 'Other'
    end
{%- endmacro %}