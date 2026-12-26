-- One row per reactor, as listed in the latest month of EIA's inventory.
-- This keeps the current state only: a reactor's status today (for example
-- Palisades, out of service but expected back) applies to its whole history.
with latest as (
    select *
    from {{ ref('nuclear_generators_monthly') }}
    qualify row_number() over (partition by reactor_id order by month_start desc) = 1
),

history as (
    select
        reactor_id,
        min(month_start) as first_listed_month,
        max(month_start) as last_listed_month
    from {{ ref('nuclear_generators_monthly') }}
    group by reactor_id
)

select
    l.reactor_id,
    l.plant_id,
    l.generator_id,
    concat(l.plant_name, ' unit ', l.generator_id) as reactor_name,
    l.plant_name,
    l.state_code,
    l.operator_company,
    l.grid_operator_code,
    l.status_code,
    l.status_description,
    l.net_summer_capacity_mw,
    l.nameplate_capacity_mw,
    h.first_listed_month,
    h.last_listed_month
from latest as l
inner join history as h
    on l.reactor_id = h.reactor_id