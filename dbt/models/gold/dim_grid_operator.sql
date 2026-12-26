-- One row per grid operator, with its current nuclear fleet.
with current_fleet as (
    select
        grid_operator_code,
        count(*) as operating_reactors,
        sum(net_summer_capacity_mw) as operating_nuclear_capacity_mw
    from {{ ref('dim_reactor') }}
    where status_code = 'OP'
    group by grid_operator_code
)

select
    o.grid_operator_code,
    o.grid_operator_name,
    o.time_zone,
    coalesce(f.operating_reactors, 0) as operating_reactors,
    coalesce(f.operating_nuclear_capacity_mw, 0) as operating_nuclear_capacity_mw
from {{ ref('grid_operators') }} as o
left join current_fleet as f
    on o.grid_operator_code = f.grid_operator_code