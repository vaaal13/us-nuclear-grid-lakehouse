-- One row per grid operator and hour: demand, generation and net exports.
with source as (
    select
        respondent as grid_operator_code,
        type,
        to_timestamp(replace(period, 'T', ' '), 'yyyy-MM-dd HH') as hour_ending_utc,
        try_cast(value as double) as reported_mw,
        _loaded_at
    from {{ source('bronze', 'region_hourly') }}
),

pivoted as (
    select
        grid_operator_code,
        hour_ending_utc,
        max(case when type = 'D' then reported_mw end) as demand_reported_mw,
        max(case when type = 'NG' then reported_mw end) as net_generation_reported_mw,
        -- Total interchange: positive means the operator exported power.
        max(case when type = 'TI' then reported_mw end) as interchange_reported_mw,
        max(_loaded_at) as _loaded_at
    from source
    group by grid_operator_code, hour_ending_utc
)

select
    concat_ws('|', p.grid_operator_code, date_format(p.hour_ending_utc, 'yyyy-MM-dd HH')) as grid_hour_key,
    p.grid_operator_code,
    p.hour_ending_utc,
    {{ local_date('p.hour_ending_utc', 'o.time_zone') }} as local_date,
    {{ plausible_mw('p.demand_reported_mw') }} as demand_mw,
    {{ plausible_mw('p.net_generation_reported_mw') }} as net_generation_mw,
    {{ plausible_mw('p.interchange_reported_mw') }} as interchange_mw,
    {{ implausible_flag('p.demand_reported_mw') }}
        or {{ implausible_flag('p.net_generation_reported_mw') }}
        or {{ implausible_flag('p.interchange_reported_mw') }} as is_implausible,
    p._loaded_at
from pivoted as p
left join {{ ref('grid_operators') }} as o
    on p.grid_operator_code = o.grid_operator_code