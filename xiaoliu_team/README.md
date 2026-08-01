# Xiao Liu's Team dataset (小刘团队) — engineering activity

Due to the private nature of internal team-productivity data, we couldn't find a relevant public dataset, so the
`xiaoliu_team` tables are engineered just as a sample dataset (much like the `ecommerce_stats` one).

The dataset models a year (2024) in the life of a small software engineering team — **小刘团队 / "Xiao Liu's Team"** —
made of two tables that overlap on the `member` column, so they can be explored individually or joined together:

* `xiaoliu_team_members`: 8 rows. The team roster (a small dimension table).
* `xiaoliu_team_activity`: ~1.9K rows. One daily activity record per member per working day.

The data is synthetic but internally consistent. Each member has their own baseline (the Team Lead reviews a lot and
commits little, senior backend engineers push the most code, the junior does fewer reviews, and so on). Work follows a
two-week sprint cadence with a deploy near the end of each sprint, a gentle ramp-up across the year, and realistic
gaps: Chinese public holidays leave whole-team gaps, and individual PTO leaves per-member gaps. This makes it a good
candidate if you want to try `SAMPLE BY`, `LATEST ON`, window functions or `JOIN`s, or to plot velocity on a chart.

---

## xiaoliu_team_members table

The roster of the team. A small dimension table with one row per member, using each member's `join_date` as the
designated timestamp. Join it against `xiaoliu_team_activity` on `member` to slice the activity by `role`, `seniority`,
`squad` or `location`.

### Table structure

```sql
CREATE TABLE IF NOT EXISTS xiaoliu_team_members (
    join_date TIMESTAMP,
    member SYMBOL capacity 256 CACHE,
    role SYMBOL capacity 256 CACHE,
    seniority SYMBOL capacity 256 CACHE,
    squad SYMBOL capacity 256 CACHE,
    location SYMBOL capacity 256 CACHE
) timestamp (join_date) PARTITION BY YEAR WAL
DEDUP UPSERT KEYS(join_date, member);
```

### Importing this table using the command line

The table can be created from the command line (change host/port as appropriate) via:

```bash
curl -G --data-urlencode query@xiaoliu_team_members_create_table.sql http://localhost:9000/exec
```

The table can be now ingested via:

```bash
curl -F data=@xiaoliu_team_members.csv "http://localhost:9000/imp?name=xiaoliu_team_members"
```

---

## xiaoliu_team_activity table

One row per member per working day of 2024 (weekends and Chinese public holidays excluded, plus some individual PTO),
starting at `2024-01-02`. Each row is a small daily summary of that member's work: how many `commits` and
`lines_added` / `lines_removed`, `pull_requests` opened, `reviews` done, `story_points` closed and `hours_logged`,
together with the `project` touched and the dominant `activity` of the day (`feature`, `bugfix`, `review`, `meeting`,
`deploy`, `testing`, `docs` or `oncall`).

### Table structure

```sql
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
```

### Importing this table using the command line

The table can be created from the command line (change host/port as appropriate) via:

```bash
curl -G --data-urlencode query@xiaoliu_team_activity_create_table.sql http://localhost:9000/exec
```

The table can be now ingested via:

```bash
curl -F data=@xiaoliu_team_activity.csv "http://localhost:9000/imp?name=xiaoliu_team_activity"
```

---

## Some questions you can ask this dataset

* Who is on the team right now? (hint: `LATEST ON`)
* What is the team's velocity for each month (commits, PRs, reviews, story points, hours)?
* How is the work distributed across the team? Who commits the most, who reviews the most?
* How do the different squads compare? (hint: `JOIN` the activity with the `xiaoliu_team_members` roster)
* Who was the top committer in each month? (hint: a CTE with `SAMPLE BY`, then `rank()`)
* Can you plot a 7-day moving average of the team's daily commits? (hint: a window function over a daily `SAMPLE BY`)
* Which days did we deploy, and who ran the release?
* What is the weekly throughput in story points and pull requests?

Find [here](./xiaoliu_team_sample_queries.sql) some SQL answers to these questions.
