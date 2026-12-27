/*
  KPI 08 : Différence moyenne de buts domicile/extérieur
  ------------------------------------------------------
  Objectif métier :
      Quantifier l'écart moyen de score en faveur de l'équipe listée à domicile
      (home_score - away_score), en distinguant le périmètre global et le
      périmètre hors terrain neutre (où l'avantage du terrain s'exprime vraiment).

  Formule :
      avg_goal_differential = AVG(home_score - away_score)
      (goal_differential est pré-calculé dans fct_matches.)

  Granularité de sortie :
      1 ligne par décennie (dim_date.decade), comparant tous matchs et matchs
      non neutres, avec les moyennes globales en colonnes fenêtres.

  Limites de couverture et biais connus :
      - Sur terrain neutre (is_neutral = TRUE), le statut « domicile » dépend
        uniquement de l'ordre d'inscription administratif du match ; il convient
        donc de lire à la fois la série globale et la série hors terrain neutre.
      - Sensible aux très larges scores historiques (ex. matchs asymétriques).
      - Couverture complète : 100 % des 49 945 matchs.

  Référence validée (documentation projet) :
      Global = +0,573 but/match (+0,673 hors matchs neutres).
*/

WITH by_decade AS (
    SELECT
        d.decade,
        COUNT(*) AS total_matches,
        SUM(f.goal_differential) AS sum_goal_differential,
        COUNT(*) FILTER (WHERE NOT f.is_neutral) AS non_neutral_matches,
        SUM(f.goal_differential) FILTER (WHERE NOT f.is_neutral) AS sum_goal_diff_non_neutral,
        COUNT(*) FILTER (WHERE f.is_neutral) AS neutral_matches,
        SUM(f.goal_differential) FILTER (WHERE f.is_neutral) AS sum_goal_diff_neutral
    FROM {{ ref('fct_matches') }} AS f
    INNER JOIN {{ ref('dim_date') }} AS d
        ON f.date_id = d.date_id
    GROUP BY d.decade
)

SELECT
    decade,
    total_matches,
    non_neutral_matches,
    neutral_matches,
    ROUND(sum_goal_differential * 1.0 / NULLIF(total_matches, 0), 3) AS avg_goal_differential,
    ROUND(sum_goal_diff_non_neutral * 1.0 / NULLIF(non_neutral_matches, 0), 3) AS avg_goal_diff_non_neutral,
    ROUND(sum_goal_diff_neutral * 1.0 / NULLIF(neutral_matches, 0), 3) AS avg_goal_diff_neutral,
    ROUND(
        SUM(sum_goal_differential) OVER () * 1.0 / NULLIF(SUM(total_matches) OVER (), 0),
        3
    ) AS global_avg_goal_differential,
    ROUND(
        SUM(sum_goal_diff_non_neutral) OVER () * 1.0 / NULLIF(SUM(non_neutral_matches) OVER (), 0),
        3
    ) AS global_avg_goal_diff_non_neutral
FROM by_decade
ORDER BY decade
