SELECT
    t.team_id,
    t.official_team_name,
    t.former_team_names AS former_team_name,
    COALESCE(NULLIF(TRIM(tc.confederation), ''), t.confederation) AS confederation,
    COALESCE(NULLIF(TRIM(tc.continent), ''), t.continent) AS continent
FROM {{ ref('int_teams_prepared') }} AS t
LEFT JOIN {{ ref('team_confederations') }} AS tc
    ON t.official_team_name = TRIM(tc.official_team_name)
