-- One row per reactor and day. EIA identifies a reactor by plant and generator.
select
    concat_ws('|', facility, generator, period) as reactor_day_key,
    concat_ws('-', facility, generator) as reactor_id,
    facility as plant_id,
    generator as generator_id,
    facilityName as plant_name,
    to_date(period) as outage_date,
    try_cast(capacity as double) as capacity_mw,
    try_cast(outage as double) as outage_mw,
    try_cast(percentOutage as double) as percent_outage,
    _loaded_at
from {{ source('bronze', 'nuclear_outages_daily') }}