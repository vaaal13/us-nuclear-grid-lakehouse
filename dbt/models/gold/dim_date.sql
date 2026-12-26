-- One row per day, from the first day of the backfill to the latest data.
with bounds as (
    select
        date'2024-01-01' as first_day,
        greatest(
            (select max(outage_date) from {{ ref('reactor_outages_daily') }}),
            (select max(local_date) from {{ ref('grid_region_hourly') }})
        ) as last_day
),

days as (
    select explode(sequence(first_day, last_day, interval 1 day)) as date_day
    from bounds
)

select
    date_day,
    year(date_day) as year,
    quarter(date_day) as quarter,
    month(date_day) as month,
    date_format(date_day, 'MMMM') as month_name,
    date_format(date_day, 'yyyy-MM') as year_month,
    -- 1 = Monday ... 7 = Sunday
    weekday(date_day) + 1 as day_of_week,
    date_format(date_day, 'EEEE') as day_name,
    weekday(date_day) >= 5 as is_weekend
from days