-- One row per grid operator, fuel and hour.
with source as (
    select * from {{ source('bronze', 'fuel_type_hourly') }}
),

typed as (
    select
        respondent as grid_operator_code,
        fueltype as fuel_code,
        -- EIA's period is the UTC hour the reading ends in, e.g. 2026-12-01T06.
        to_timestamp(replace(period, 'T', ' '), 'yyyy-MM-dd HH') as hour_ending_utc,
        try_cast(value as double) as reported_mw,
        _loaded_at
    from source
)

select
    concat_ws('|', t.grid_operator_code, t.fuel_code, date_format(t.hour_ending_utc, 'yyyy-MM-dd HH'))
        as grid_fuel_hour_key,
    t.grid_operator_code,
    t.fuel_code,
    t.hour_ending_utc,
    {{ local_date('t.hour_ending_utc', 'o.time_zone') }} as local_date,
    {{ plausible_mw('t.reported_mw') }} as generation_mw,
    {{ implausible_flag('t.reported_mw') }} as is_implausible,
    t._loaded_at
from typed as t
left join {{ ref('grid_operators') }} as o
    on t.grid_operator_code = o.grid_operator_code