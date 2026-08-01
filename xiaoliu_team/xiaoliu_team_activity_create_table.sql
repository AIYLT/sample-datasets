CREATE TABLE IF NOT EXISTS xiaoliu_team_activity (
    ts TIMESTAMP,
    member SYMBOL capacity 256 CACHE,
    project SYMBOL capacity 256 CACHE,
    activity SYMBOL capacity 256 CACHE,
    commits INT,
    lines_added LONG,
    lines_removed LONG,
    pull_requests INT,
    reviews INT,
    story_points DOUBLE,
    hours_logged DOUBLE
) timestamp (ts) PARTITION BY MONTH WAL
DEDUP UPSERT KEYS(ts, member);
