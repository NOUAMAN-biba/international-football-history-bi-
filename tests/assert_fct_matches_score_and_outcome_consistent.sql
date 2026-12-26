-- Vérifie la cohérence métier des scores, résultats, tirs au but et buts tardifs sur fct_matches
SELECT
    match_id,
    home_score,
    away_score,
    total_goals,
    goal_differential,
    is_home_win,
    is_away_win,
    is_draw,
    has_shootout,
    shootout_winner_team_id,
    late_goals_after_75_count,
    goals_with_known_minute_count
FROM {{ ref('fct_matches') }}
WHERE total_goals != (home_score + away_score)
   OR goal_differential != (home_score - away_score)
   OR (CAST(is_home_win AS INTEGER) + CAST(is_away_win AS INTEGER) + CAST(is_draw AS INTEGER)) != 1
   OR (has_shootout AND shootout_winner_team_id IS NULL)
   OR (has_shootout AND shootout_winner_team_id NOT IN (home_team_id, away_team_id))
   OR (late_goals_after_75_count > goals_with_known_minute_count)
