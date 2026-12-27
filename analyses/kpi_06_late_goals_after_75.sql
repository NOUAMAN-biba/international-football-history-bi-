/*
  KPI 06 : Proportion de buts tardifs après la 75e minute (%)
  -----------------------------------------------------------
  Objectif métier :
      Mesurer l'évolution de la part des buts inscrits en fin de rencontre
      (minute > 75, incluant le temps additionnel et les prolongations),
      indicateur de fatigue, de remplacements et d'intensité de fin de match.

  Formule :
      late_goals_pct = SUM(late_goals_after_75_count) * 100.0
                       / NULLIF(SUM(goals_with_known_minute_count), 0)

  Granularité de sortie :
      1 ligne par décennie documentée (dim_date.decade), en utilisant les
      compteurs pré-agrégés de fct_matches afin de respecter la granularité
      match de la table de faits sans perte d'additivité.

  Limites de couverture et biais connus :
      - Couverture PARTIELLE : goalscorers.csv débute en 1916 et ne documente
        que 15 540 matchs sur 49 945 (31,1 % des matchs).
      - Sur les 47 914 buts enregistrés, 254 ont une minute manquante ('NA')
        et sont donc exclus du dénominateur (47 660 buts à minute connue).
      - Les résultats avant 1950 reposent sur des volumes nettement inférieurs.
      - Inclut les buts de prolongation (minute > 90) ; l'indicateur exact
        correspond à goal_minute > 75 dans int_goalscorers_by_match.

  Référence validée (documentation projet) :
      Global = 22,04 % (10 505 / 47 660 buts à minute connue).
*/

WITH by_decade AS (
    SELECT
        d.decade,
        COUNT(*) AS total_matches_in_decade,
        COUNT(*) FILTER (WHERE f.is_goalscorers_documented) AS documented_matches,
        SUM(f.recorded_goals_count) FILTER (WHERE f.is_goalscorers_documented) AS recorded_goals,
        SUM(f.goals_with_known_minute_count) FILTER (WHERE f.is_goalscorers_documented) AS known_minute_goals,
        SUM(f.late_goals_after_75_count) FILTER (WHERE f.is_goalscorers_documented) AS late_goals_after_75
    FROM {{ ref('fct_matches') }} AS f
    INNER JOIN {{ ref('dim_date') }} AS d
        ON f.date_id = d.date_id
    GROUP BY d.decade
)

SELECT
    decade,
    total_matches_in_decade,
    documented_matches,
    ROUND(documented_matches * 100.0 / NULLIF(total_matches_in_decade, 0), 2) AS match_coverage_pct,
    recorded_goals,
    known_minute_goals,
    late_goals_after_75,
    ROUND(late_goals_after_75 * 100.0 / NULLIF(known_minute_goals, 0), 2) AS late_goals_pct,
    ROUND(
        SUM(late_goals_after_75) OVER () * 100.0 / NULLIF(SUM(known_minute_goals) OVER (), 0),
        2
    ) AS global_late_goals_pct
FROM by_decade
WHERE known_minute_goals > 0
ORDER BY decade
