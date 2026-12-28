-- Vérifie la correspondance stricte 1-pour-1 et la propagation exacte des attributs
-- entre le référentiel seeds/team_confederations.csv et la dimension dim_team.
SELECT
    COALESCE(dt.official_team_name, TRIM(tc.official_team_name)) AS official_team_name,
    dt.confederation AS dim_confederation,
    NULLIF(TRIM(tc.confederation), '') AS seed_confederation,
    dt.continent AS dim_continent,
    NULLIF(TRIM(tc.continent), '') AS seed_continent
FROM {{ ref('dim_team') }} AS dt
FULL OUTER JOIN {{ ref('team_confederations') }} AS tc
    ON dt.official_team_name = TRIM(tc.official_team_name)
WHERE dt.official_team_name IS NULL
   OR tc.official_team_name IS NULL
   OR dt.confederation IS DISTINCT FROM NULLIF(TRIM(tc.confederation), '')
   OR dt.continent IS DISTINCT FROM NULLIF(TRIM(tc.continent), '')
