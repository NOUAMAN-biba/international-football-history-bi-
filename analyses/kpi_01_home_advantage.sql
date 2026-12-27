/*
  KPI 01 : Avantage du domicile (Taux de victoire à domicile hors terrain neutre)
  ---------------------------------------------------------------------------
  Objectif métier :
      Mesurer l'avantage du terrain en calculant la proportion de matchs gagnés
      par l'équipe recevante lorsque le match n'est pas disputé sur terrain neutre.

  Formule :
      home_win_rate_pct = Victoires domicile (non neutres) / Matchs non neutres * 100

  Granularité de sortie :
      1 ligne par décennie (dim_date.decade), complétée par la référence globale
      calculée par fonction fenêtre sur l'ensemble de la période.

  Limites de couverture et biais connus :
      - Les matchs sur terrain neutre (is_neutral = TRUE) sont exclus du
        dénominateur pour ne pas diluer l'avantage du terrain.
      - Inclut les rencontres amicales et officielles ; les sélections non-FIFA
        sont présentes tant que l'enrichissement team_confederations n'est pas fusionné.
      - Les décennies 1870–1890 comptent peu de matchs (variance élevée).

  Référence validée (documentation projet) :
      Global = 50,73 % (18 603 / 36 669 matchs non neutres).
*/

WITH by_decade AS (
    SELECT
        d.decade,
        COUNT(*) AS total_matches,
        COUNT(*) FILTER (WHERE f.is_neutral) AS neutral_matches_excluded,
        COUNT(*) FILTER (WHERE NOT f.is_neutral) AS non_neutral_matches,
        COUNT(*) FILTER (WHERE NOT f.is_neutral AND f.is_home_win) AS home_wins,
        COUNT(*) FILTER (WHERE NOT f.is_neutral AND f.is_draw) AS home_draws,
        COUNT(*) FILTER (WHERE NOT f.is_neutral AND f.is_away_win) AS away_wins
    FROM {{ ref('fct_matches') }} AS f
    INNER JOIN {{ ref('dim_date') }} AS d
        ON f.date_id = d.date_id
    GROUP BY d.decade
)

SELECT
    decade,
    total_matches,
    neutral_matches_excluded,
    non_neutral_matches,
    home_wins,
    home_draws,
    away_wins,
    ROUND(home_wins * 100.0 / NULLIF(non_neutral_matches, 0), 2) AS home_win_rate_pct,
    ROUND(home_draws * 100.0 / NULLIF(non_neutral_matches, 0), 2) AS draw_rate_non_neutral_pct,
    ROUND(away_wins * 100.0 / NULLIF(non_neutral_matches, 0), 2) AS away_win_rate_pct,
    ROUND(
        SUM(home_wins) OVER () * 100.0 / NULLIF(SUM(non_neutral_matches) OVER (), 0),
        2
    ) AS global_home_win_rate_pct
FROM by_decade
ORDER BY decade
