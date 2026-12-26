-- By construction, a matched outage day has less nuclear power than its
-- baseline, from comparable days only. Anything else means the logic broke.
select *
from {{ ref('agg_outage_replacement') }}
where is_matched
  and (nuclear_lost_mw <= 0 or baseline_days < {{ var('min_baseline_days') }})