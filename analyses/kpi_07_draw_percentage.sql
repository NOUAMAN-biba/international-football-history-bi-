/*
  KPI 07 : Pourcentage de matchs nuls (%)
  ---------------------------------------
  Objectif métier :
      Suivre la tendance des matchs nuls dans le temps et selon le type de
      compétition (Amical, Régional, Mondial) pour apprécier l'équilibre
      compétitif et le caractère défensif des rencontres.

  Formule :
      draw_rate_pct = Matchs nuls (is_draw = TRUE) / Total matchs * 100

  Granularité de sortie :
      1 ligne par couple (décennie, tournament_type), complétée par le taux
      global de référence sur l'ensemble des 49 945 matchs.

  Limites de couverture et biais connus :
      - Un match nul suivi d'une séance de tirs au but reste comptabilisé comme
        match nul au score réglementaire (conformément aux règles FIFA/results.csv).
      - La catégorie 'Mondial' regroupe des tournois mondiaux historiques et
        récents (Coupe du Monde, Jeux Olympiques, CONIFA, etc.) définis dans
        int_tournaments_classified.

  Référence validée (documentation projet) :
      Global = 22,71 % (11 341 / 49 945 matchs).
*/

WITH by_decade_type AS (
    SELECT
        d.decade,
        tr.tournament_type,
        COUNT(*) AS total_matches,
        COUNT(*) FILTER (WHERE f.is_draw) AS draw_matches,
        COUNT(*) FILTER (WHERE f.is_draw AND f.has_shootout) AS draws_with_shootout
    FROM {{ ref('fct_matches') }} AS f
    INNER JOIN {{ ref('dim_date') }} AS d
        ON f.date_id = d.date_id
    INNER JOIN {{ ref('dim_tournament') }} AS tr
        ON f.tournament_id = tr.tournament_id
    GROUP BY d.decade, tr.tournament_type
)

SELECT
    decade,
    tournament_type,
    total_matches,
    draw_matches,
    draws_with_shootout,
    ROUND(draw_matches * 100.0 / NULLIF(total_matches, 0), 2) AS draw_rate_pct,
    ROUND(
        SUM(draw_matches) OVER () * 100.0 / NULLIF(SUM(total_matches) OVER (), 0),
        2
    ) AS global_draw_rate_pct
FROM by_decade_type
ORDER BY decade, tournament_type
