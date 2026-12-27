/*
  KPI 04 : Ratio de victoires par équipe (hors tirs au but)
  ---------------------------------------------------------
  Objectif métier :
      Comparer la domination historique des sélections nationales en ramenant
      chaque match à la granularité « équipe x match » via UNION ALL des rôles
      domicile (home_team_id) et extérieur (away_team_id).

  Formule :
      win_ratio = Victoires (hors tirs au but) / Matchs disputés

  Granularité de sortie :
      1 ligne par sélection (dim_team.official_team_name), filtrée à >= 50 matchs
      pour éviter le bruit statistique des petits échantillons.

  Limites de couverture et biais connus :
      - Les victoires aux tirs au but ne comptent pas comme victoires (score nul).
      - dim_team inclut des sélections non-FIFA ou historiques (ex. Padania, Jersey).
      - confederation et continent sont déjà exposées mais resteront à NULL tant
        que la branche feat/enrichment-quality-tests n'est pas fusionnée.

  Référence validée (documentation projet) :
      Global (99 890 participations) = 0,3865 (38 604 victoires).
      Sur >= 500 matchs : Brésil (0,6345), Espagne (0,5937), Allemagne (0,5794).
*/

WITH team_matches AS (
    SELECT
        home_team_id AS team_id,
        is_home_win AS is_win,
        is_draw,
        is_away_win AS is_loss,
        home_score AS goals_for,
        away_score AS goals_against
    FROM {{ ref('fct_matches') }}

    UNION ALL

    SELECT
        away_team_id AS team_id,
        is_away_win AS is_win,
        is_draw,
        is_home_win AS is_loss,
        away_score AS goals_for,
        home_score AS goals_against
    FROM {{ ref('fct_matches') }}
),

global_benchmark AS (
    SELECT
        ROUND(COUNT(*) FILTER (WHERE is_win) * 1.0 / NULLIF(COUNT(*), 0), 4) AS global_win_ratio
    FROM team_matches
)

SELECT
    dt.official_team_name,
    dt.confederation,
    dt.continent,
    COUNT(*) AS matches_played,
    COUNT(*) FILTER (WHERE tm.is_win) AS matches_won,
    COUNT(*) FILTER (WHERE tm.is_draw) AS matches_drawn,
    COUNT(*) FILTER (WHERE tm.is_loss) AS matches_lost,
    SUM(tm.goals_for) AS goals_for,
    SUM(tm.goals_against) AS goals_against,
    SUM(tm.goals_for) - SUM(tm.goals_against) AS goal_diff,
    ROUND(COUNT(*) FILTER (WHERE tm.is_win) * 1.0 / NULLIF(COUNT(*), 0), 4) AS win_ratio,
    ROUND(COUNT(*) FILTER (WHERE tm.is_win) * 100.0 / NULLIF(COUNT(*), 0), 2) AS win_rate_pct,
    gb.global_win_ratio
FROM team_matches AS tm
INNER JOIN {{ ref('dim_team') }} AS dt
    ON tm.team_id = dt.team_id
CROSS JOIN global_benchmark AS gb
GROUP BY
    dt.official_team_name,
    dt.confederation,
    dt.continent,
    gb.global_win_ratio
HAVING COUNT(*) >= 50
ORDER BY win_ratio DESC, matches_played DESC, dt.official_team_name ASC
