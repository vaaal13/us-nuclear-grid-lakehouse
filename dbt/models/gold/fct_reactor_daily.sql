-- One row per reactor and day.
select
    o.reactor_day_key,
    o.reactor_id,
    r.grid_operator_code,
    o.outage_date as date_day,
    o.capacity_mw,
    o.outage_mw,
    o.capacity_mw - o.outage_mw as available_mw,
    o.percent_outage,
    -- In outage = at least half the reactor's capacity is out. This leaves
    -- out small derates and end-of-cycle coastdowns. EIA doesn't tell us
    -- whether an outage was planned (refuelling) or not, so we don't claim to.
    o.percent_outage >= 50 as is_in_outage
from {{ ref('reactor_outages_daily') }} as o
left join {{ ref('dim_reactor') }} as r
    on o.reactor_id = r.reactor_id