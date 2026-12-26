-- Gold must keep every reactor day from silver: no rows lost or duplicated by joins.
select silver_rows, gold_rows
from (
    select
        (select count(*) from {{ ref('reactor_outages_daily') }}) as silver_rows,
        (select count(*) from {{ ref('fct_reactor_daily') }}) as gold_rows
)
where silver_rows <> gold_rows