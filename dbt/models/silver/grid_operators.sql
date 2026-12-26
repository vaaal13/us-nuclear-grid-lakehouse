-- Grid operators (balancing authorities) with at least one nuclear reactor.
-- Time zones come from the offsets in EIA's own bulk files. MISO reports in
-- Eastern Standard Time all year, so it has no daylight saving.
select * from values
    ('BPAT', 'Bonneville Power Administration', 'America/Los_Angeles'),
    ('CISO', 'California ISO', 'America/Los_Angeles'),
    ('CPLE', 'Duke Energy Progress East', 'America/New_York'),
    ('DUK', 'Duke Energy Carolinas', 'America/New_York'),
    ('ERCO', 'ERCOT (Texas)', 'America/Chicago'),
    ('FPL', 'Florida Power & Light', 'America/New_York'),
    ('ISNE', 'ISO New England', 'America/New_York'),
    ('MISO', 'Midcontinent ISO', 'Etc/GMT+5'),
    ('NYIS', 'New York ISO', 'America/New_York'),
    ('PJM', 'PJM Interconnection', 'America/New_York'),
    ('SCEG', 'Dominion Energy South Carolina', 'America/New_York'),
    ('SOCO', 'Southern Company', 'America/Chicago'),
    ('SRP', 'Salt River Project (Arizona)', 'America/Phoenix'),
    ('SWPP', 'Southwest Power Pool', 'America/Chicago'),
    ('TVA', 'Tennessee Valley Authority', 'America/Chicago')
    as t(grid_operator_code, grid_operator_name, time_zone)