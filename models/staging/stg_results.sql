SELECT
    CAST(date AS DATE) AS match_date,
    NULLIF(TRIM(home_team), 'NA') AS home_team,
    NULLIF(TRIM(away_team), 'NA') AS away_team,
    CAST(home_score AS INTEGER) AS home_score,
    CAST(away_score AS INTEGER) AS away_score,
    NULLIF(TRIM(tournament), 'NA') AS tournament_name,
    NULLIF(TRIM(city), 'NA') AS city,
    NULLIF(TRIM(country), 'NA') AS country,
    CAST(neutral AS BOOLEAN) AS is_neutral
FROM {{ source('raw', 'raw_results') }}
