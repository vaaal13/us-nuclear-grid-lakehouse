-- One row per grid operator and outage day: how much nuclear power the grid
-- lost that day, and how its other sources changed to cover it.
--
-- Method (matched days). For each grid:
--   1. Typical nuclear output = the 95th percentile of its daily average.
--   2. Outage day = nuclear at least max(300 MW, 8% of typical) below typical.
--   3. Baseline = days within 60 days with nuclear near typical, demand within
--      4% and wind + solar within 5% of demand. So the main difference between
--      an outage day and its baseline is the missing nuclear power.
--   4. Lost nuclear = baseline average minus the outage day. The change in gas,
--      coal, hydro and net exports against the baseline shows what covered it.
-- This shows a pattern, not proof of cause.
{% set window = var('baseline_window_days') %}
{% set min_days = var('min_baseline_days') %}

with fuel_daily as (
    select
        grid_operator_code,
        local_date,
        avg(case when fuel_group = 'Nuclear' then generation_mw end) as nuclear_mw,
        count(case when fuel_group = 'Nuclear' then generation_mw end) as nuclear_hours,
        avg(case when fuel_code = 'NG' then generation_mw end) as gas_mw,
        avg(case when fuel_code = 'COL' then generation_mw end) as coal_mw,
        avg(case when fuel_code = 'WAT' then generation_mw end) as hydro_mw,
        avg(case when fuel_code = 'WND' then generation_mw end) as wind_mw,
        avg(case when fuel_code = 'SUN' then generation_mw end) as solar_mw
    from {{ ref('fct_grid_hourly') }}
    group by grid_operator_code, local_date
),

demand_daily as (
    select
        grid_operator_code,
        local_date,
        avg(demand_mw) as demand_mw,
        count(demand_mw) as demand_hours,
        avg(interchange_mw) as interchange_mw
    from {{ ref('fct_grid_demand_hourly') }}
    group by grid_operator_code, local_date
),

grid_daily as (
    -- Complete days only: the first and last day of the data are partial.
    select
        f.grid_operator_code,
        f.local_date,
        f.nuclear_mw,
        coalesce(f.gas_mw, 0) as gas_mw,
        coalesce(f.coal_mw, 0) as coal_mw,
        coalesce(f.hydro_mw, 0) as hydro_mw,
        coalesce(f.wind_mw, 0) + coalesce(f.solar_mw, 0) as wind_solar_mw,
        d.demand_mw,
        coalesce(d.interchange_mw, 0) as interchange_mw
    from fuel_daily as f
    inner join demand_daily as d
        on f.grid_operator_code = d.grid_operator_code
        and f.local_date = d.local_date
    where f.local_date >= date'2024-01-01'
      and f.nuclear_hours >= 20
      and d.demand_hours >= 20
),

typical as (
    select
        grid_operator_code,
        percentile_disc(0.95) within group (order by nuclear_mw) as typical_nuclear_mw
    from grid_daily
    group by grid_operator_code
),

classified as (
    select
        g.*,
        t.typical_nuclear_mw,
        greatest(300, 0.08 * t.typical_nuclear_mw) as outage_threshold_mw,
        t.typical_nuclear_mw - g.nuclear_mw as shortfall_mw
    from grid_daily as g
    inner join typical as t
        on g.grid_operator_code = t.grid_operator_code
),

outage_days as (
    select * from classified where shortfall_mw >= outage_threshold_mw
),

baseline as (
    select
        o.grid_operator_code,
        o.local_date,
        count(b.local_date) as baseline_days,
        avg(b.nuclear_mw) as nuclear_mw,
        avg(b.gas_mw) as gas_mw,
        avg(b.coal_mw) as coal_mw,
        avg(b.hydro_mw) as hydro_mw,
        avg(b.interchange_mw) as interchange_mw
    from outage_days as o
    inner join classified as b
        on b.grid_operator_code = o.grid_operator_code
        and abs(datediff(b.local_date, o.local_date)) <= {{ window }}
        and b.shortfall_mw < o.outage_threshold_mw * 0.5
        and abs(b.demand_mw / o.demand_mw - 1) < 0.04
        and abs(b.wind_solar_mw - o.wind_solar_mw) < 0.05 * o.demand_mw
    group by o.grid_operator_code, o.local_date
),

reactors as (
    select
        grid_operator_code,
        date_day,
        count_if(is_in_outage) as reactors_in_outage,
        sum(outage_mw) as reported_outage_mw
    from {{ ref('fct_reactor_daily') }}
    group by grid_operator_code, date_day
),

joined as (
    select
        o.grid_operator_code,
        o.local_date,
        o.typical_nuclear_mw,
        o.nuclear_mw,
        o.demand_mw,
        coalesce(b.baseline_days, 0) as baseline_days,
        coalesce(b.baseline_days, 0) >= {{ min_days }} as is_matched,
        b.nuclear_mw as baseline_nuclear_mw,
        b.nuclear_mw - o.nuclear_mw as nuclear_lost_mw,
        o.gas_mw - b.gas_mw as gas_change_mw,
        o.coal_mw - b.coal_mw as coal_change_mw,
        o.hydro_mw - b.hydro_mw as hydro_change_mw,
        -- Interchange is positive for exports, so a fall in it means the grid
        -- exported less (or imported more) to cover the loss.
        b.interchange_mw - o.interchange_mw as net_exports_drop_mw,
        coalesce(r.reactors_in_outage, 0) as reactors_in_outage,
        coalesce(r.reported_outage_mw, 0) as reported_outage_mw
    from outage_days as o
    left join baseline as b
        on o.grid_operator_code = b.grid_operator_code
        and o.local_date = b.local_date
    left join reactors as r
        on o.grid_operator_code = r.grid_operator_code
        and o.local_date = r.date_day
)

select
    concat_ws('|', grid_operator_code, cast(local_date as string)) as grid_outage_day_key,
    grid_operator_code,
    local_date as date_day,
    typical_nuclear_mw,
    nuclear_mw,
    demand_mw,
    baseline_days,
    is_matched,
    -- Without enough comparable days there is nothing fair to compare against,
    -- so the comparison is left empty rather than guessed.
    case when is_matched then baseline_nuclear_mw end as baseline_nuclear_mw,
    case when is_matched then nuclear_lost_mw end as nuclear_lost_mw,
    case when is_matched then gas_change_mw end as gas_change_mw,
    case when is_matched then coal_change_mw end as coal_change_mw,
    case when is_matched then hydro_change_mw end as hydro_change_mw,
    case when is_matched then net_exports_drop_mw end as net_exports_drop_mw,
    reactors_in_outage,
    reported_outage_mw
from joined