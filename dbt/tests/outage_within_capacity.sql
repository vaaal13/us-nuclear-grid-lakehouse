-- A reactor can't lose more capacity than it has.
select *
from {{ ref('reactor_outages_daily') }}
where outage_mw > capacity_mw
   or outage_mw < 0
   or percent_outage not between 0 and 100