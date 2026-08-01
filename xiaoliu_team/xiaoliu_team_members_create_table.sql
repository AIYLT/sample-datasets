CREATE TABLE IF NOT EXISTS xiaoliu_team_members (
    join_date TIMESTAMP,
    member SYMBOL capacity 256 CACHE,
    role SYMBOL capacity 256 CACHE,
    seniority SYMBOL capacity 256 CACHE,
    squad SYMBOL capacity 256 CACHE,
    location SYMBOL capacity 256 CACHE
) timestamp (join_date) PARTITION BY YEAR WAL
DEDUP UPSERT KEYS(join_date, member);
