SELECT
    CAST(date AS DATE) AS match_date,
    NULLIF(TRIM(home_team), 'NA') AS home_team,
    NULLIF(TRIM(away_team), 'NA') AS away_team,
    NULLIF(TRIM(winner), 'NA') AS shootout_winner,
    NULLIF(NULLIF(TRIM(first_shooter), 'NA'), '') AS first_shooter
FROM {{ source('raw', 'raw_shootouts') }}
