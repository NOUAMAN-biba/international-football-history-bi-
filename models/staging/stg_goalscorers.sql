SELECT
    CAST(date AS DATE) AS match_date,
    NULLIF(TRIM(home_team), 'NA') AS home_team,
    NULLIF(TRIM(away_team), 'NA') AS away_team,
    NULLIF(TRIM(team), 'NA') AS team_name,
    NULLIF(TRIM(scorer), 'NA') AS scorer_name,
    TRY_CAST(NULLIF(TRIM(minute), 'NA') AS INTEGER) AS goal_minute,
    CAST(own_goal AS BOOLEAN) AS is_own_goal,
    CAST(penalty AS BOOLEAN) AS is_penalty
FROM {{ source('raw', 'raw_goalscorers') }}
