-- One row per nuclear generator and month, as listed in EIA's inventory.
select
    concat_ws('|', plantid, generatorid, period) as generator_month_key,
    concat_ws('-', plantid, generatorid) as reactor_id,
    plantid as plant_id,
    generatorid as generator_id,
    plantName as plant_name,
    stateid as state_code,
    entityName as operator_company,
    balancing_authority_code as grid_operator_code,
    status as status_code,
    statusDescription as status_description,
    to_date(concat(period, '-01')) as month_start,
    try_cast(nameplate_capacity_mw as double) as nameplate_capacity_mw,
    try_cast(net_summer_capacity_mw as double) as net_summer_capacity_mw,
    _loaded_at
from {{ source('bronze', 'nuclear_generators_monthly') }}