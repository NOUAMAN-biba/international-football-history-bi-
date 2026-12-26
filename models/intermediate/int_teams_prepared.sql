WITH all_teams AS (
    SELECT home_team AS team_name FROM {{ ref('stg_results') }}
    UNION
    SELECT away_team AS team_name FROM {{ ref('stg_results') }}
),
former_names_agg AS (
    SELECT
        current_team_name,
        STRING_AGG(former_team_name, ', ' ORDER BY start_date) AS former_team_names,
        COUNT(*) AS former_names_count,
        MIN(start_date) AS earliest_former_start_date,
        MAX(end_date) AS latest_former_end_date
    FROM {{ ref('stg_former_names') }}
    GROUP BY current_team_name
)

SELECT
    MD5(t.team_name) AS team_id,
    t.team_name AS official_team_name,
    fn.former_team_names,
    COALESCE(fn.former_names_count, 0) AS former_names_count,
    fn.earliest_former_start_date,
    fn.latest_former_end_date,
    -- Enrichissements externes non disponibles dans les CSV Kaggle bruts (à alimenter en étape Marts/Seed)
    CAST(NULL AS VARCHAR) AS confederation,
    CAST(NULL AS VARCHAR) AS continent
FROM all_teams AS t
LEFT JOIN former_names_agg AS fn
    ON t.team_name = fn.current_team_name
