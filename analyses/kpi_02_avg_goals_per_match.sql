/*
  KPI 02 : Moyenne de buts par match
  ----------------------------------
  Objectif métier :
      Suivre l'évolution du caractère offensif vs défensif du football
      international depuis 1872 (évolutions tactiques, arbitrage, professionnalisation).

  Formule :
      avg_goals_per_match = SUM(total_goals) / COUNT(*)
      (total_goals = home_score + away_score, hors séances de tirs au but)

  Granularité de sortie :
      1 ligne par décennie (dim_date.decade), avec détail officiels vs amicaux
      et moyenne globale de référence en colonne fenêtre.

  Limites de couverture et biais connus :
      - Les buts inscrits lors des séances de tirs au but sont exclus.
      - Les décennies 1870–1890 comportent peu de matchs (variance élevée).
      - Couverture complète : 100 % des 49 945 matchs de results.csv.

  Référence validée (documentation projet) :
      Global = 2,94 buts/match (146 777 buts / 49 945 matchs).
*/

WITH by_decade AS (
    SELECT
        d.decade,
        COUNT(*) AS total_matches,
        SUM(f.total_goals) AS total_goals,
        SUM(f.home_score) AS total_home_goals,
        SUM(f.away_score) AS total_away_goals,
        COUNT(*) FILTER (WHERE tr.is_official) AS official_matches,
        SUM(f.total_goals) FILTER (WHERE tr.is_official) AS official_goals,
        COUNT(*) FILTER (WHERE NOT tr.is_official) AS friendly_matches,
        SUM(f.total_goals) FILTER (WHERE NOT tr.is_official) AS friendly_goals
    FROM {{ ref('fct_matches') }} AS f
    INNER JOIN {{ ref('dim_date') }} AS d
        ON f.date_id = d.date_id
    INNER JOIN {{ ref('dim_tournament') }} AS tr
        ON f.tournament_id = tr.tournament_id
    GROUP BY d.decade
)

SELECT
    decade,
    total_matches,
    total_goals,
    total_home_goals,
    total_away_goals,
    ROUND(total_goals * 1.0 / NULLIF(total_matches, 0), 2) AS avg_goals_per_match,
    ROUND(official_goals * 1.0 / NULLIF(official_matches, 0), 2) AS avg_goals_official,
    ROUND(friendly_goals * 1.0 / NULLIF(friendly_matches, 0), 2) AS avg_goals_friendly,
    ROUND(
        SUM(total_goals) OVER () * 1.0 / NULLIF(SUM(total_matches) OVER (), 0),
        2
    ) AS global_avg_goals_per_match
FROM by_decade
ORDER BY decade
