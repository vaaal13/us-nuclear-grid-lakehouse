-- One row per continuous outage: consecutive days a reactor was in outage.
with report_days as (
    -- EIA skips some days for every reactor (e.g. Thanksgiving 2026). Counting
    -- report days instead of calendar days keeps a missing day from splitting
    -- one outage into two.
    select date_day, row_number() over (order by date_day) as report_day_number
    from (select distinct date_day from {{ ref('fct_reactor_daily') }})
),

outage_days as (
    select
        f.reactor_id,
        f.grid_operator_code,
        f.date_day,
        f.outage_mw,
        d.report_day_number
            - row_number() over (partition by f.reactor_id order by f.date_day) as island
    from {{ ref('fct_reactor_daily') }} as f
    inner join report_days as d
        on f.date_day = d.date_day
    where f.is_in_outage
),

data_range as (
    select min(date_day) as first_day, max(date_day) as last_day
    from report_days
)

select
    concat_ws('|', o.reactor_id, cast(min(o.date_day) as string)) as outage_event_key,
    o.reactor_id,
    o.grid_operator_code,
    min(o.date_day) as start_date,
    max(o.date_day) as end_date,
    datediff(max(o.date_day), min(o.date_day)) + 1 as duration_days,
    count(*) as reported_days,
    avg(o.outage_mw) as avg_outage_mw,
    max(o.outage_mw) as max_outage_mw,
    -- Daily figures are MW, so a day contributes MW x 24 hours.
    sum(o.outage_mw) * 24 as outage_mwh,
    -- Outages cut off by the edges of the data: their real length is unknown.
    min(o.date_day) = r.first_day as started_before_data,
    max(o.date_day) = r.last_day as is_ongoing
from outage_days as o
cross join data_range as r
group by o.reactor_id, o.grid_operator_code, o.island, r.first_day, r.last_day