-- Reports the grid readings blanked for being impossibly large. They come
-- from EIA's source data, so this warns instead of failing the build.
{{ config(severity='warn') }}

select 'grid_region_hourly' as model, grid_hour_key as row_key
from {{ ref('grid_region_hourly') }}
where is_implausible
union all
select 'grid_fuel_hourly', grid_fuel_hour_key
from {{ ref('grid_fuel_hourly') }}
where is_implausible