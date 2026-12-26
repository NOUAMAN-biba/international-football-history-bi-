# Guide de connexion Metabase et requêtes SQL du Dashboard

## 1. État de Metabase et installation

Sur cet environnement, **Metabase n'est pas encore installé** et le daemon **Docker Desktop n'est pas démarré** (`DOCKER_EC=-1`). Java (`JDK 21`) et la CLI Docker (`29.4.1`) sont présents sur la machine.

Deux options d'installation sont possibles :

### Option A — Via Docker (recommandée une fois Docker Desktop démarré)
1. Télécharger le driver communautaire DuckDB pour Metabase (`duckdb.metabase-driver.jar`, dépôt [`MotherDuck/metabase_duckdb_driver`](https://github.com/MotherDuck/metabase_duckdb_driver)) dans un dossier local (ex. `./metabase-plugins/`).
   > **Note de compatibilité importante** : la base `dev.duckdb` a été générée avec `DuckDB 2.0.0`. Vérifier que la version de `duckdb.metabase-driver.jar` embarque une version `duckdb_jdbc` compatible avec le format DuckDB 2.0.
2. Lancer Metabase en montant le plugin et le dossier contenant `dev.duckdb` en lecture seule (`:ro`) :
   ```powershell
   docker run -d -p 3000:3000 `
     -v "C:\Users\Nouaman\Documents\M1\BI\Projet_BI\metabase-plugins:/plugins" `
     -v "C:\Users\Nouaman\Documents\M1\BI\Projet_BI\projet_bi:/data:ro" `
     --name metabase-football metabase/metabase
   ```

### Option B — Via JAR Java (`JDK 21` déjà installé)
1. Télécharger `metabase.jar` et placer `duckdb.metabase-driver.jar` dans un sous-dossier `plugins/` au même niveau que `metabase.jar`.
2. Lancer : `java -jar metabase.jar`, puis ouvrir `http://localhost:3000`.

---

## 2. Connexion à `dev.duckdb` en lecture seule

Dans Metabase (**Admin → Bases de données → Ajouter une base**) :
* **Type de base** : `DuckDB`
* **Chemin du fichier** : `/data/dev.duckdb` *(Docker)* ou `C:\Users\Nouaman\Documents\M1\BI\Projet_BI\projet_bi\dev.duckdb` *(JAR local)*
* **Mode lecture seule (obligatoire)** : activer l'option **Read-only** (ou ajouter `?access_mode=read_only` au chemin selon la version du driver).
  * *Pourquoi ?* DuckDB n'autorise qu'un seul processus en écriture. Sans lecture seule, Metabase bloque les exécutions `dbt build` / `dbt run` (`IOException: Could not set lock on file`).

---

## 3. Paramètres / Filtres du tableau de bord

Créer 5 variables de filtre au niveau du tableau de bord Metabase (et les relier aux variables SQL `{{...}}` de chaque question) :

| Filtre dashboard | Type Metabase | Colonne cible dans le schéma en étoile |
| :--- | :--- | :--- |
| `annee` | Nombre (ou Field Filter) | `dim_date.year` |
| `decennie` | Nombre | `dim_date.decade` |
| `equipe` | Texte / Catégorie | `dim_team.official_team_name` |
| `tournoi` | Texte / Catégorie | `dim_tournament.tournament_name` |
| `pays` | Texte / Catégorie | `dim_location.country` |

*(Les requêtes ci-dessous utilisent le SQL DuckDB pur sur le schéma `main` ; les blocs optionnels `[[ ... ]]` entre doubles crochets correspondent à la syntaxe native des filtres Metabase. Pour exécuter hors Metabase, retirer simplement les lignes `[[ ... ]]`).*

---

## 4. Les 8 requêtes SQL validées (1 par KPI)

### KPI 01 – Taux de victoire à domicile (`%` hors terrain neutre)
*Visuel conseillé : Courbe d'évolution par décennie + carte KPI globale.*
```sql
SELECT
    d.decade,
    COUNT(*) FILTER (WHERE NOT f.is_neutral) AS non_neutral_matches,
    COUNT(*) FILTER (WHERE NOT f.is_neutral AND f.is_home_win) AS home_wins,
    ROUND(
        COUNT(*) FILTER (WHERE NOT f.is_neutral AND f.is_home_win) * 100.0
        / NULLIF(COUNT(*) FILTER (WHERE NOT f.is_neutral), 0),
        2
    ) AS home_win_rate_pct
FROM main.fct_matches AS f
JOIN main.dim_date AS d ON f.date_id = d.date_id
JOIN main.dim_team AS ht ON f.home_team_id = ht.team_id
JOIN main.dim_team AS at ON f.away_team_id = at.team_id
JOIN main.dim_tournament AS tr ON f.tournament_id = tr.tournament_id
JOIN main.dim_location AS l ON f.location_id = l.location_id
WHERE 1 = 1
    [[AND d.year = {{annee}}]]
    [[AND d.decade = {{decennie}}]]
    [[AND (ht.official_team_name = {{equipe}} OR at.official_team_name = {{equipe}})]]
    [[AND tr.tournament_name = {{tournoi}}]]
    [[AND l.country = {{pays}}]]
GROUP BY d.decade
ORDER BY d.decade;
```

### KPI 02 – Moyenne de buts par match
*Visuel conseillé : Courbe temporelle par année (ou décennie) + comparaison par compétition.*
```sql
SELECT
    d.year,
    d.decade,
    COUNT(*) AS total_matches,
    SUM(f.total_goals) AS total_goals,
    ROUND(SUM(f.total_goals) * 1.0 / COUNT(*), 2) AS avg_goals_per_match
FROM main.fct_matches AS f
JOIN main.dim_date AS d ON f.date_id = d.date_id
JOIN main.dim_team AS ht ON f.home_team_id = ht.team_id
JOIN main.dim_team AS at ON f.away_team_id = at.team_id
JOIN main.dim_tournament AS tr ON f.tournament_id = tr.tournament_id
JOIN main.dim_location AS l ON f.location_id = l.location_id
WHERE 1 = 1
    [[AND d.year = {{annee}}]]
    [[AND d.decade = {{decennie}}]]
    [[AND (ht.official_team_name = {{equipe}} OR at.official_team_name = {{equipe}})]]
    [[AND tr.tournament_name = {{tournoi}}]]
    [[AND l.country = {{pays}}]]
GROUP BY d.year, d.decade
ORDER BY d.year;
```

### KPI 03 – Part des matchs amicaux (`%`)
> **Vérification de classification** : dans `int_tournaments_classified`, seul `tournament_name = 'Friendly'` (`18 263` matchs) est classé `Amical` (`is_official = FALSE`). Cinq tournois portant *Friendship* dans leur intitulé (`109` matchs au total, ex. *African Friendship Games*) restent classés `Régional` (`is_official = TRUE`) conformément à la règle métier de `results.csv`.

*Visuel conseillé : Aire empilée 100 % (officiels vs amicaux) par décennie.*
```sql
SELECT
    d.decade,
    COUNT(*) FILTER (WHERE NOT tr.is_official) AS friendly_matches,
    COUNT(*) FILTER (WHERE tr.is_official) AS official_matches,
    COUNT(*) AS total_matches,
    ROUND(COUNT(*) FILTER (WHERE NOT tr.is_official) * 100.0 / COUNT(*), 2) AS friendly_share_pct
FROM main.fct_matches AS f
JOIN main.dim_date AS d ON f.date_id = d.date_id
JOIN main.dim_team AS ht ON f.home_team_id = ht.team_id
JOIN main.dim_team AS at ON f.away_team_id = at.team_id
JOIN main.dim_tournament AS tr ON f.tournament_id = tr.tournament_id
JOIN main.dim_location AS l ON f.location_id = l.location_id
WHERE 1 = 1
    [[AND d.year = {{annee}}]]
    [[AND d.decade = {{decennie}}]]
    [[AND (ht.official_team_name = {{equipe}} OR at.official_team_name = {{equipe}})]]
    [[AND tr.tournament_name = {{tournoi}}]]
    [[AND l.country = {{pays}}]]
GROUP BY d.decade
ORDER BY d.decade;
```

### KPI 04 – Ratio de victoires par équipe (matchs uniquement, hors tirs au but)
*Visuel conseillé : Barres horizontales Top N / tableau triable avec filtre `era` et seuil minimal de matchs.*
```sql
WITH team_matches AS (
    SELECT f.home_team_id AS team_id, f.is_home_win AS is_win, f.date_id, f.tournament_id, f.location_id
    FROM main.fct_matches AS f
    UNION ALL
    SELECT f.away_team_id AS team_id, f.is_away_win AS is_win, f.date_id, f.tournament_id, f.location_id
    FROM main.fct_matches AS f
)
SELECT
    dt.official_team_name,
    COUNT(*) AS matches_played,
    COUNT(*) FILTER (WHERE tm.is_win) AS matches_won,
    ROUND(COUNT(*) FILTER (WHERE tm.is_win) * 1.0 / COUNT(*), 4) AS win_ratio
FROM team_matches AS tm
JOIN main.dim_team AS dt ON tm.team_id = dt.team_id
JOIN main.dim_date AS d ON tm.date_id = d.date_id
JOIN main.dim_tournament AS tr ON tm.tournament_id = tr.tournament_id
JOIN main.dim_location AS l ON tm.location_id = l.location_id
WHERE 1 = 1
    [[AND d.year = {{annee}}]]
    [[AND d.decade = {{decennie}}]]
    [[AND dt.official_team_name = {{equipe}}]]
    [[AND tr.tournament_name = {{tournoi}}]]
    [[AND l.country = {{pays}}]]
GROUP BY dt.official_team_name
HAVING COUNT(*) >= 50
ORDER BY win_ratio DESC, matches_played DESC;
```

### KPI 05 – Taux de réussite aux tirs au but par équipe
*Visuel conseillé : Tableau / barres horizontales affichant le taux de réussite ET le nombre de séances disputées (`HAVING COUNT(*) >= 5` pour éviter les 100 % sur 1 seule séance).*
```sql
WITH team_shootouts AS (
    SELECT
        f.home_team_id AS team_id,
        (f.shootout_winner_team_id = f.home_team_id) AS won_shootout,
        f.date_id,
        f.tournament_id,
        f.location_id
    FROM main.fct_matches AS f
    WHERE f.has_shootout = TRUE
    UNION ALL
    SELECT
        f.away_team_id AS team_id,
        (f.shootout_winner_team_id = f.away_team_id) AS won_shootout,
        f.date_id,
        f.tournament_id,
        f.location_id
    FROM main.fct_matches AS f
    WHERE f.has_shootout = TRUE
)
SELECT
    dt.official_team_name,
    COUNT(*) AS shootouts_played,
    COUNT(*) FILTER (WHERE ts.won_shootout) AS shootouts_won,
    ROUND(COUNT(*) FILTER (WHERE ts.won_shootout) * 100.0 / COUNT(*), 2) AS shootout_win_rate_pct
FROM team_shootouts AS ts
JOIN main.dim_team AS dt ON ts.team_id = dt.team_id
JOIN main.dim_date AS d ON ts.date_id = d.date_id
JOIN main.dim_tournament AS tr ON ts.tournament_id = tr.tournament_id
JOIN main.dim_location AS l ON ts.location_id = l.location_id
WHERE 1 = 1
    [[AND d.year = {{annee}}]]
    [[AND d.decade = {{decennie}}]]
    [[AND dt.official_team_name = {{equipe}}]]
    [[AND tr.tournament_name = {{tournoi}}]]
    [[AND l.country = {{pays}}]]
GROUP BY dt.official_team_name
HAVING COUNT(*) >= 5
ORDER BY shootout_win_rate_pct DESC, shootouts_played DESC;
```

### KPI 06 – Taux de buts tardifs (`+75'`)
> **Limite de couverture** : basé uniquement sur les `15 540` matchs documentés dans `goalscorers.csv` (`47 660` buts dont la minute est connue, sur `49 945` matchs au total).

*Visuel conseillé : Courbe d'évolution par décennie + note de couverture.*
```sql
SELECT
    d.decade,
    COUNT(*) AS documented_matches,
    SUM(f.late_goals_after_75_count) AS late_goals_after_75,
    SUM(f.goals_with_known_minute_count) AS known_minute_goals,
    ROUND(
        SUM(f.late_goals_after_75_count) * 100.0
        / NULLIF(SUM(f.goals_with_known_minute_count), 0),
        2
    ) AS late_goals_pct
FROM main.fct_matches AS f
JOIN main.dim_date AS d ON f.date_id = d.date_id
JOIN main.dim_team AS ht ON f.home_team_id = ht.team_id
JOIN main.dim_team AS at ON f.away_team_id = at.team_id
JOIN main.dim_tournament AS tr ON f.tournament_id = tr.tournament_id
JOIN main.dim_location AS l ON f.location_id = l.location_id
WHERE f.is_goalscorers_documented = TRUE
    [[AND d.year = {{annee}}]]
    [[AND d.decade = {{decennie}}]]
    [[AND (ht.official_team_name = {{equipe}} OR at.official_team_name = {{equipe}})]]
    [[AND tr.tournament_name = {{tournoi}}]]
    [[AND l.country = {{pays}}]]
GROUP BY d.decade
HAVING SUM(f.goals_with_known_minute_count) > 0
ORDER BY d.decade;
```

### KPI 07 – Pourcentage de matchs nuls (`%`)
*Visuel conseillé : Courbe par décennie ventilée par `tournament_type`.*
```sql
SELECT
    d.decade,
    tr.tournament_type,
    COUNT(*) FILTER (WHERE f.is_draw) AS draw_matches,
    COUNT(*) AS total_matches,
    ROUND(COUNT(*) FILTER (WHERE f.is_draw) * 100.0 / COUNT(*), 2) AS draw_rate_pct
FROM main.fct_matches AS f
JOIN main.dim_date AS d ON f.date_id = d.date_id
JOIN main.dim_team AS ht ON f.home_team_id = ht.team_id
JOIN main.dim_team AS at ON f.away_team_id = at.team_id
JOIN main.dim_tournament AS tr ON f.tournament_id = tr.tournament_id
JOIN main.dim_location AS l ON f.location_id = l.location_id
WHERE 1 = 1
    [[AND d.year = {{annee}}]]
    [[AND d.decade = {{decennie}}]]
    [[AND (ht.official_team_name = {{equipe}} OR at.official_team_name = {{equipe}})]]
    [[AND tr.tournament_name = {{tournoi}}]]
    [[AND l.country = {{pays}}]]
GROUP BY d.decade, tr.tournament_type
ORDER BY d.decade, tr.tournament_type;
```

### KPI 08 – Différence de buts moyenne (`home_score - away_score`)
*Visuel conseillé : Courbe d'écart moyen domicile/extérieur par décennie.*
```sql
SELECT
    d.decade,
    COUNT(*) AS total_matches,
    ROUND(AVG(f.goal_differential), 3) AS avg_goal_differential
FROM main.fct_matches AS f
JOIN main.dim_date AS d ON f.date_id = d.date_id
JOIN main.dim_team AS ht ON f.home_team_id = ht.team_id
JOIN main.dim_team AS at ON f.away_team_id = at.team_id
JOIN main.dim_tournament AS tr ON f.tournament_id = tr.tournament_id
JOIN main.dim_location AS l ON f.location_id = l.location_id
WHERE 1 = 1
    [[AND d.year = {{annee}}]]
    [[AND d.decade = {{decennie}}]]
    [[AND (ht.official_team_name = {{equipe}} OR at.official_team_name = {{equipe}})]]
    [[AND tr.tournament_name = {{tournoi}}]]
    [[AND l.country = {{pays}}]]
GROUP BY d.decade
ORDER BY d.decade;
```
