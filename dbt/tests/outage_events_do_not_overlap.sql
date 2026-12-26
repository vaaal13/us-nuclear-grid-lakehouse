-- A reactor can't be in two outages at once, and an outage can't end before it starts.
select a.outage_event_key, b.outage_event_key as overlapping_key
from {{ ref('fct_outage_event') }} as a
inner join {{ ref('fct_outage_event') }} as b
    on a.reactor_id = b.reactor_id
    and a.outage_event_key < b.outage_event_key
    and a.start_date <= b.end_date
    and b.start_date <= a.end_date
union all
select outage_event_key, null
from {{ ref('fct_outage_event') }}
where end_date < start_date or reported_days > duration_days