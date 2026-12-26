WITH numbered_matches AS (
    SELECT
        match_date,
        home_team,
        away_team,
        home_score,
        away_score,
        tournament_name,
        city,
        country,
        is_neutral,
        COUNT(*) OVER (
            PARTITION BY match_date, home_team, away_team
        ) AS same_day_pair_count,
        ROW_NUMBER() OVER (
            PARTITION BY match_date, home_team, away_team
            ORDER BY home_score, away_score, tournament_name, city, country, is_neutral
        ) AS match_occurrence_num
    FROM {{ ref('stg_results') }}
)

SELECT
    MD5(
        CONCAT_WS(
            '|',
            CAST(match_date AS VARCHAR),
            home_team,
            away_team,
            CAST(match_occurrence_num AS VARCHAR)
        )
    ) AS match_id,
    CAST(STRFTIME(match_date, '%Y%m%d') AS INTEGER) AS date_id,
    MD5(home_team) AS home_team_id,
    MD5(away_team) AS away_team_id,
    MD5(tournament_name) AS tournament_id,
    MD5(CONCAT_WS('|', city, country, CAST(is_neutral AS VARCHAR))) AS location_id,
    match_date,
    home_team,
    away_team,
    home_score,
    away_score,
    tournament_name,
    city,
    country,
    is_neutral,
    same_day_pair_count,
    match_occurrence_num,
    (same_day_pair_count > 1) AS is_same_day_duplicate_pair
FROM numbered_matches
