SELECT
    match_date,
    home_team,
    away_team,
    COUNT(*) AS recorded_goals_count,
    COUNT(*) FILTER (WHERE goal_minute IS NOT NULL) AS goals_with_known_minute_count,
    COUNT(*) FILTER (WHERE goal_minute IS NULL) AS goals_missing_minute_count,
    COUNT(*) FILTER (WHERE goal_minute > 75) AS late_goals_after_75_count,
    COUNT(*) FILTER (WHERE goal_minute > 90) AS extra_time_goals_count,
    COUNT(*) FILTER (WHERE is_penalty) AS penalty_goals_count,
    COUNT(*) FILTER (WHERE is_own_goal) AS own_goals_count
FROM {{ ref('stg_goalscorers') }}
GROUP BY
    match_date,
    home_team,
    away_team
