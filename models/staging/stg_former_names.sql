SELECT
    TRIM("current") AS current_team_name,
    TRIM(former) AS former_team_name,
    CAST(start_date AS DATE) AS start_date,
    CAST(end_date AS DATE) AS end_date
FROM {{ ref('former_names') }}
