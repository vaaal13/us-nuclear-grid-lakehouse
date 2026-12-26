-- The hour ending at local midnight belongs to the day before, as in EIA's
-- bulk files. Checks one known case: PJM's hour ending 2026-12-02 05:00 UTC
-- is midnight in New York, so its local date is 1 December.
select *
from {{ ref('grid_region_hourly') }}
where grid_operator_code = 'PJM'
  and hour_ending_utc = timestamp'2026-12-02 05:00:00'
  and local_date <> date'2026-12-01'