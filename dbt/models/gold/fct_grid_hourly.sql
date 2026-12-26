-- One row per grid operator, fuel and hour.
select
    grid_fuel_hour_key,
    grid_operator_code,
    fuel_code,
    {{ fuel_name('fuel_code') }} as fuel_name,
    {{ fuel_group('fuel_code') }} as fuel_group,
    hour_ending_utc,
    local_date,
    generation_mw,
    is_implausible
from {{ ref('grid_fuel_hourly') }}