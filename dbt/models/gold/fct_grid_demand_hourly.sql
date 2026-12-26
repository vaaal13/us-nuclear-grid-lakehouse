-- One row per grid operator and hour.
select
    grid_hour_key,
    grid_operator_code,
    hour_ending_utc,
    local_date,
    demand_mw,
    net_generation_mw,
    -- Positive = the grid exported power to its neighbours that hour.
    interchange_mw,
    is_implausible
from {{ ref('grid_region_hourly') }}