/*
  KPI 05 : Réussite aux tirs au but (%)
  -------------------------------------
  Objectif métier :
      Mesurer l'efficacité des sélections lors des séances de tirs au but
      (depuis 1967), en mettant en regard le taux de réussite et le volume
      de séances disputées.

  Formule :
      shootout_win_rate_pct = Séances gagnées / Séances disputées * 100
      (1 séance appariée génère 2 lignes via UNION ALL : équipe domicile et visiteuse.)

  Granularité de sortie :
      1 ligne par sélection (dim_team.official_team_name), filtrée à >= 5 séances
      pour éviter d'afficher des taux artificiels de 100 % sur 1 ou 2 séances.

  Limites de couverture et biais connus :
      - Sur les 700 séances de shootouts.csv, 699 sont appariées à un match exact
        dans results.csv. La séance non appariée (2011-06-29 Saare County vs
        Åland Islands) est exclue de fct_matches car la date/l'ordre diffèrent
        (2011-06-26 dans results.csv).
      - 37 séances appariées concernent un match dont le score du jour n'est pas
        nul (is_shootout_on_non_draw = TRUE, ex. matchs aller-retour).
      - Au niveau global, le taux est mécaniquement de 50,00 % (1 vainqueur / 2 équipes).

  Référence validée (documentation projet) :
      Global = 50,00 % (699 séances appariées ; 53,51 % pour l'équipe domicile).
*/

WITH team_shootouts AS (
    SELECT
        f.home_team_id AS team_id,
        (f.shootout_winner_team_id = f.home_team_id) AS won_shootout,
        TRUE AS is_home_listed,
        f.is_shootout_on_non_draw
    FROM {{ ref('fct_matches') }} AS f
    WHERE f.has_shootout = TRUE

    UNION ALL

    SELECT
        f.away_team_id AS team_id,
        (f.shootout_winner_team_id = f.away_team_id) AS won_shootout,
        FALSE AS is_home_listed,
        f.is_shootout_on_non_draw
    FROM {{ ref('fct_matches') }} AS f
    WHERE f.has_shootout = TRUE
),

global_benchmark AS (
    SELECT
        COUNT(*) / 2 AS total_matched_shootouts,
        ROUND(COUNT(*) FILTER (WHERE won_shootout) * 100.0 / NULLIF(COUNT(*), 0), 2) AS global_shootout_win_rate_pct
    FROM team_shootouts
)

SELECT
    dt.official_team_name,
    dt.confederation,
    dt.continent,
    COUNT(*) AS shootouts_played,
    COUNT(*) FILTER (WHERE ts.won_shootout) AS shootouts_won,
    COUNT(*) FILTER (WHERE NOT ts.won_shootout) AS shootouts_lost,
    COUNT(*) FILTER (WHERE ts.is_shootout_on_non_draw) AS non_draw_shootouts,
    ROUND(COUNT(*) FILTER (WHERE ts.won_shootout) * 100.0 / NULLIF(COUNT(*), 0), 2) AS shootout_win_rate_pct,
    gb.total_matched_shootouts,
    gb.global_shootout_win_rate_pct
FROM team_shootouts AS ts
INNER JOIN {{ ref('dim_team') }} AS dt
    ON ts.team_id = dt.team_id
CROSS JOIN global_benchmark AS gb
GROUP BY
    dt.official_team_name,
    dt.confederation,
    dt.continent,
    gb.total_matched_shootouts,
    gb.global_shootout_win_rate_pct
HAVING COUNT(*) >= 5
ORDER BY shootout_win_rate_pct DESC, shootouts_played DESC, dt.official_team_name ASC
