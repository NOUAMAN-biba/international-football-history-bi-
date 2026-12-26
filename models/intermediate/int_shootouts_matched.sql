SELECT
    s.match_date,
    s.home_team,
    s.away_team,
    s.shootout_winner,
    MD5(s.shootout_winner) AS shootout_winner_team_id,
    s.first_shooter,
    m.match_id,
    m.home_score,
    m.away_score,
    (m.match_id IS NOT NULL) AS is_matched_to_result,
    (m.match_id IS NOT NULL AND m.home_score != m.away_score) AS is_non_draw_result,
    CASE
        WHEN m.match_id IS NULL THEN 'unmatched_in_results'
        WHEN m.home_score != m.away_score THEN 'matched_non_draw_result'
        ELSE 'matched_draw_result'
    END AS shootout_match_status
FROM {{ ref('stg_shootouts') }} AS s
LEFT JOIN {{ ref('int_matches_base') }} AS m
    ON s.match_date = m.match_date
    AND s.home_team = m.home_team
    AND s.away_team = m.away_team
    AND m.match_occurrence_num = 1
