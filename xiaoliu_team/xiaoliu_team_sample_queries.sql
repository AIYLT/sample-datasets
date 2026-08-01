-- The current team roster (latest known record for each member)

SELECT
  member,
  role,
  seniority,
  squad,
  location,
  join_date
FROM xiaoliu_team_members
LATEST ON join_date PARTITION BY member
ORDER BY join_date;


-- Team velocity for each month (commits, PRs, reviews, story points, hours)

SELECT
  ts,
  SUM(commits) AS total_commits,
  SUM(pull_requests) AS total_pull_requests,
  SUM(reviews) AS total_reviews,
  ROUND(SUM(story_points), 1) AS total_story_points,
  ROUND(SUM(hours_logged), 1) AS total_hours
FROM xiaoliu_team_activity
SAMPLE BY 1M ALIGN TO CALENDAR;


-- How is the work distributed across the team? (totals per member)

SELECT
  member,
  count() AS active_days,
  SUM(commits) AS total_commits,
  SUM(lines_added) AS total_lines_added,
  SUM(lines_removed) AS total_lines_removed,
  SUM(pull_requests) AS total_pull_requests,
  SUM(reviews) AS total_reviews,
  ROUND(SUM(story_points), 1) AS total_story_points
FROM xiaoliu_team_activity
ORDER BY total_story_points DESC;


-- Compare the squads by joining the activity with the roster dimension table

SELECT
  m.squad,
  count() AS active_days,
  SUM(a.commits) AS total_commits,
  ROUND(AVG(a.hours_logged), 2) AS avg_hours_per_day,
  ROUND(SUM(a.story_points), 1) AS total_story_points
FROM xiaoliu_team_activity a
JOIN xiaoliu_team_members m ON a.member = m.member
GROUP BY m.squad
ORDER BY total_story_points DESC;


-- Who was the top committer in each month? (CTE + window rank())

WITH monthly AS (
  SELECT
    ts,
    member,
    SUM(commits) AS commits
  FROM xiaoliu_team_activity
  SAMPLE BY 1M ALIGN TO CALENDAR
)
SELECT ts, member, commits
FROM (
  SELECT
    ts,
    member,
    commits,
    rank() OVER (PARTITION BY ts ORDER BY commits DESC) AS rnk
  FROM monthly
)
WHERE rnk = 1
ORDER BY ts;


-- 7-day moving average of the team's daily commits

WITH daily AS (
  SELECT
    ts,
    SUM(commits) AS team_commits
  FROM xiaoliu_team_activity
  SAMPLE BY 1d ALIGN TO CALENDAR
)
SELECT
  ts,
  team_commits,
  ROUND(AVG(team_commits) OVER (ORDER BY ts ROWS BETWEEN 6 PRECEDING AND CURRENT ROW), 2) AS commits_7d_avg
FROM daily;


-- Every release: which days did we deploy, and who ran it?

SELECT
  ts,
  member,
  project,
  commits,
  hours_logged
FROM xiaoliu_team_activity
WHERE activity = 'deploy'
ORDER BY ts;


-- Weekly throughput: story points closed and PRs opened per week

SELECT
  ts,
  ROUND(SUM(story_points), 1) AS story_points,
  SUM(pull_requests) AS pull_requests
FROM xiaoliu_team_activity
SAMPLE BY 7d ALIGN TO CALENDAR;
