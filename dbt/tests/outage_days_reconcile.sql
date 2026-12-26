-- Every reactor day in outage belongs to exactly one outage event.
select reactor_days, event_days
from (
    select
        (select count_if(is_in_outage) from {{ ref('fct_reactor_daily') }}) as reactor_days,
        (select sum(reported_days) from {{ ref('fct_outage_event') }}) as event_days
)
where reactor_days <> event_days