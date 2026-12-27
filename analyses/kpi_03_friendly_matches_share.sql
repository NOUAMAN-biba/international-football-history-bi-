/*
  KPI 03 : Part des matchs amicaux (%)
  ------------------------------------
  Objectif métier :
      Mesurer l'équilibre historique entre rencontres amicales et compétitions
      officielles afin d'illustrer la structuration progressive du calendrier
      international (Coupe du Monde, tournois continentaux, Ligues des Nations).

  Formule :
      friendly_share_pct = Matchs non officiels (NOT is_official) / Total matchs * 100

  Granularité de sortie :
      1 ligne par décennie (dim_date.decade), avec répartition Amical / Régional / Mondial.

  Limites de couverture et biais connus :
      - Dans int_tournaments_classified, seul tournament_name = 'Friendly'
        (18 263 matchs) est classé Amical (is_official = FALSE).
      - Cinq tournois portant « Friendship » dans leur intitulé (106 matchs au
        total : African Friendship Games 55, United Arab Emirates Friendship
        Tournament 31, Beijing International Friendship Tournament 10,
        International Friendship Championship 6, Guangzhou International
        Friendship Tournament 4) restent classés « Régional »
        (is_official = TRUE) selon la règle métier existante.

  Référence validée (documentation projet) :
      Global = 36,57 % (18 263 / 49 945 matchs).
*/

WITH by_decade AS (
    SELECT
        d.decade,
        COUNT(*) AS total_matches,
        COUNT(*) FILTER (WHERE NOT tr.is_official) AS friendly_matches,
        COUNT(*) FILTER (WHERE tr.is_official) AS official_matches,
        COUNT(*) FILTER (WHERE tr.tournament_type = 'Mondial') AS world_matches,
        COUNT(*) FILTER (WHERE tr.tournament_type = 'Régional') AS regional_matches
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
    friendly_matches,
    official_matches,
    world_matches,
    regional_matches,
    ROUND(friendly_matches * 100.0 / NULLIF(total_matches, 0), 2) AS friendly_share_pct,
    ROUND(official_matches * 100.0 / NULLIF(total_matches, 0), 2) AS official_share_pct,
    ROUND(
        SUM(friendly_matches) OVER () * 100.0 / NULLIF(SUM(total_matches) OVER (), 0),
        2
    ) AS global_friendly_share_pct
FROM by_decade
ORDER BY decade
