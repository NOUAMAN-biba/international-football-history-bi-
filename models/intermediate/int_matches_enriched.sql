WITH shootouts_valid AS (
    SELECT
        match_id,
        shootout_winner,
        shootout_winner_team_id,
        first_shooter,
        is_non_draw_result,
        shootout_match_status
    FROM {{ ref('int_shootouts_matched') }}
    WHERE is_matched_to_result = TRUE
)

SELECT
    m.match_id,
    m.date_id,
    m.home_team_id,
    m.away_team_id,
    m.tournament_id,
    m.location_id,
    m.match_date,
    YEAR(m.match_date) AS match_year,
    CAST(FLOOR(YEAR(m.match_date) / 10) * 10 AS INTEGER) AS match_decade,
    m.home_team,
    m.away_team,
    m.home_score,
    m.away_score,
    (m.home_score + m.away_score) AS total_goals,
    (m.home_score - m.away_score) AS goal_differential,
    (m.home_score > m.away_score) AS is_home_win,
    (m.away_score > m.home_score) AS is_away_win,
    (m.home_score = m.away_score) AS is_draw,
    m.tournament_name,
    m.city,
    m.country,
    m.is_neutral,
    m.same_day_pair_count,
    m.match_occurrence_num,
    m.is_same_day_duplicate_pair,
    (s.match_id IS NOT NULL) AS has_shootout,
    s.shootout_winner,
    s.shootout_winner_team_id,
    s.first_shooter,
    COALESCE(s.is_non_draw_result, FALSE) AS is_shootout_on_non_draw,
    s.shootout_match_status,
    (g.recorded_goals_count IS NOT NULL) AS is_goalscorers_documented,
    COALESCE(g.recorded_goals_count, 0) AS recorded_goals_count,
    COALESCE(g.goals_with_known_minute_count, 0) AS goals_with_known_minute_count,
    COALESCE(g.goals_missing_minute_count, 0) AS goals_missing_minute_count,
    COALESCE(g.late_goals_after_75_count, 0) AS late_goals_after_75_count,
    COALESCE(g.extra_time_goals_count, 0) AS extra_time_goals_count,
    COALESCE(g.penalty_goals_count, 0) AS penalty_goals_count,
    COALESCE(g.own_goals_count, 0) AS own_goals_count
FROM {{ ref('int_matches_base') }} AS m
LEFT JOIN shootouts_valid AS s
    ON m.match_id = s.match_id
LEFT JOIN {{ ref('int_goalscorers_by_match') }} AS g
    ON m.match_date = g.match_date
    AND m.home_team = g.home_team
    AND m.away_team = g.away_team
    AND m.match_occurrence_num = 1
