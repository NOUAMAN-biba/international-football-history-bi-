# Guide du tableau de bord Metabase — Histoire du football international (1872–2026)

## 1. Architecture & compatibilité vérifiée

Pour éviter tout conflit de format de base ou de version Java, les versions suivantes sont alignées :

| Composant | Version recommandée | Rôle |
| :--- | :--- | :--- |
| **DuckDB** | `2.0.1` | Base analytique locale (`dev.duckdb`) régénérée par `dbt build` |
| **Driver Metabase DuckDB** | `motherduckdb/metabase_duckdb_driver` **`2.0.1.0`** | Driver JDBC embarquant DuckDB `2.0.1` (`duckdb.metabase-driver.jar`) |
| **Metabase** | **`v0.65.2`** *(JAR standalone)* | Version officiellement prise en charge par le driver `2.0.1.0` |
| **Java (JRE)** | **Eclipse Temurin JRE 21** *(portable)* | Requis par Metabase `v0.53+` (sans modifier un éventuel JDK 17 système) |

### Démarrage local via JAR Java (sans Docker)
1. Placer `metabase.jar` dans un dossier local **hors du dépôt Git** (ex. `<dossier_metabase>\`).
2. Placer `duckdb.metabase-driver.jar` dans le sous-dossier `plugins\` au même niveau que `metabase.jar`.
3. Lancer Metabase avec JRE 21 :
   ```powershell
   cd <dossier_metabase>
   .\jre21\jdk-21*\bin\java.exe -jar .\metabase.jar
   ```
4. Ouvrir `http://localhost:3000`.

### Alternative via Docker
```powershell
docker run -d -p 3000:3000 `
  -v "<dossier_plugins>:/plugins" `
  -v "<dossier_repo>:/data:ro" `
  --name metabase-football metabase/metabase:v0.65.2
```

---

## 2. Connexion à `dev.duckdb` en lecture seule (obligatoire)

Dans Metabase (**Admin → Bases de données → Ajouter une base**) :
* **Type de base** : `DuckDB`
* **Chemin du fichier** : `<chemin_absolu>\dev.duckdb` *(JAR local)* ou `/data/dev.duckdb` *(Docker)*
* **Mode lecture seule** : **activé** (`read_only = true` / option *Read-only*).
  * *Pourquoi ?* DuckDB n'autorise qu'un seul processus en écriture. Sans lecture seule, Metabase bloque les exécutions `dbt build` (`IOException: Could not set lock on file`).

---

## 3. Filtres globaux du tableau de bord

### Filtres actifs (5)
| Variable SQL Metabase | Type de filtre | Colonne cible |
| :--- | :--- | :--- |
| `annee` | Nombre | `dim_date.year` |
| `decennie` | Nombre | `dim_date.decade` |
| `equipe` | Texte / Catégorie | `dim_team.official_team_name` |
| `tournoi` | Texte / Catégorie | `dim_tournament.tournament_name` |
| `pays` | Texte / Catégorie | `dim_location.country` |

### Filtres préparés à activer après fusion de `feat/enrichment-quality-tests` (2)
| Variable SQL Metabase | Type de filtre | Colonne cible | État actuel sur cette branche |
| :--- | :--- | :--- | :--- |
| `confederation` | Texte / Catégorie | `dim_team.confederation` | Colonne `NULL` — prêt dans les requêtes ci-dessous |
| `continent` | Texte / Catégorie | `dim_team.continent` | Colonne `NULL` — prêt dans les requêtes ci-dessous |

> **Activation post-fusion** : dès que la branche `feat/enrichment-quality-tests` sera fusionnée dans `main` (et que `dbt build` aura peuplé `dim_team.confederation` et `dim_team.continent`), il suffit de décommenter les 2 lignes `[[AND ...]]` dans chaque question et d'ajouter les 2 filtres sur le dashboard.

---

## 4. Parcours narratif du tableau de bord (4 sections, 8 KPIs)

1. **Section 1 — Structuration de l'histoire (1872–2026)**
   * **KPI 03** — *Part des matchs amicaux vs officiels* (Aire/barres empilées 100 % par décennie)
   * *Message clé* : la part des amicaux chute de **63,30 %** (1920) à **25,11 %** (2020).
2. **Section 2 — Évolution tactique et intensité du jeu**
   * **KPI 02** — *Moyenne de buts par match* (Courbe temporelle par décennie)
   * **KPI 07** — *Pourcentage de matchs nuls* (Courbe par décennie ventilée par `tournament_type`)
   * **KPI 06** — *Buts tardifs après la 75e minute* (Courbe par décennie + note de couverture partielle `goalscorers.csv` : **15 540 / 49 945** matchs)
   * *Message clé* : creux offensif des années **1980** (**2,53** buts/match, **26,22 %** de nuls hors neutre) et montée des buts tardifs (**16,00 % → 23,61 %**).
3. **Section 3 — L'avantage du terrain face à la neutralisation**
   * **KPI 01** — *Taux de victoire à domicile (hors terrain neutre)* (Courbe par décennie)
   * **KPI 08** — *Différence moyenne de buts domicile/extérieur* (Double courbe : global vs hors terrain neutre)
   * *Message clé* : avantage domicile stable (**50,73 %**) ; la baisse apparente de KPI 08 global (**+0,866 → +0,484**) vient surtout de la hausse des matchs neutres (**12,52 % → 33,34 %**).
4. **Section 4 — Domination et sang-froid des nations**
   * **KPI 04** — *Ratio de victoires par équipe* (Barres horizontales / tableau triable, seuil `>= 50` matchs ; mention des sélections non-FIFA)
   * **KPI 05** — *Réussite aux tirs au but* (Tableau / barres affichant `%` ET nombre de séances, seuil `>= 5` séances)

*(Pour exécuter les requêtes hors Metabase, utiliser directement les fichiers compilables [`analyses/kpi_01_*.sql`](../analyses/) à `kpi_08_*.sql` ou retirer les lignes `[[ ... ]]`.)*

---

## 5. Les 8 requêtes SQL Metabase (prêtes à copier / injecter)

### KPI 01 — Avantage du domicile (`%` hors terrain neutre)
*Visuel : Courbe par décennie (`home_win_rate_pct`).*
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
JOIN main.dim_team AS home_t ON f.home_team_id = home_t.team_id
JOIN main.dim_team AS away_t ON f.away_team_id = away_t.team_id
JOIN main.dim_tournament AS tr ON f.tournament_id = tr.tournament_id
JOIN main.dim_location AS l ON f.location_id = l.location_id
WHERE 1 = 1
    [[AND d.year = {{annee}}]]
    [[AND d.decade = {{decennie}}]]
    [[AND (home_t.official_team_name = {{equipe}} OR away_t.official_team_name = {{equipe}})]]
    [[AND tr.tournament_name = {{tournoi}}]]
    [[AND l.country = {{pays}}]]
    -- Filtres préparés (à décommenter après fusion de feat/enrichment-quality-tests) :
    -- [[AND (home_t.confederation = {{confederation}} OR away_t.confederation = {{confederation}})]]
    -- [[AND (home_t.continent = {{continent}} OR away_t.continent = {{continent}})]]
GROUP BY d.decade
ORDER BY d.decade;
```

### KPI 02 — Moyenne de buts par match
*Visuel : Courbe par décennie (`avg_goals_per_match`).*
```sql
SELECT
    d.decade,
    COUNT(*) AS total_matches,
    SUM(f.total_goals) AS total_goals,
    ROUND(SUM(f.total_goals) * 1.0 / NULLIF(COUNT(*), 0), 2) AS avg_goals_per_match
FROM main.fct_matches AS f
JOIN main.dim_date AS d ON f.date_id = d.date_id
JOIN main.dim_team AS home_t ON f.home_team_id = home_t.team_id
JOIN main.dim_team AS away_t ON f.away_team_id = away_t.team_id
JOIN main.dim_tournament AS tr ON f.tournament_id = tr.tournament_id
JOIN main.dim_location AS l ON f.location_id = l.location_id
WHERE 1 = 1
    [[AND d.year = {{annee}}]]
    [[AND d.decade = {{decennie}}]]
    [[AND (home_t.official_team_name = {{equipe}} OR away_t.official_team_name = {{equipe}})]]
    [[AND tr.tournament_name = {{tournoi}}]]
    [[AND l.country = {{pays}}]]
    -- [[AND (home_t.confederation = {{confederation}} OR away_t.confederation = {{confederation}})]]
    -- [[AND (home_t.continent = {{continent}} OR away_t.continent = {{continent}})]]
GROUP BY d.decade
ORDER BY d.decade;
```

### KPI 03 — Part des matchs amicaux (`%`)
> **Note de classification** : seul `tournament_name = 'Friendly'` (`18 263` matchs) est classé `Amical` (`is_official = FALSE`). Cinq tournois portant *Friendship* (`106` matchs au total : *African Friendship Games* `55`, *United Arab Emirates Friendship Tournament* `31`, *Beijing International Friendship Tournament* `10`, *International Friendship Championship* `6`, *Guangzhou International Friendship Tournament* `4`) restent classés `Régional`.

*Visuel : Barres empilées / courbe `friendly_share_pct` vs `official_share_pct` par décennie.*
```sql
SELECT
    d.decade,
    COUNT(*) FILTER (WHERE NOT tr.is_official) AS friendly_matches,
    COUNT(*) FILTER (WHERE tr.is_official) AS official_matches,
    COUNT(*) AS total_matches,
    ROUND(COUNT(*) FILTER (WHERE NOT tr.is_official) * 100.0 / NULLIF(COUNT(*), 0), 2) AS friendly_share_pct,
    ROUND(COUNT(*) FILTER (WHERE tr.is_official) * 100.0 / NULLIF(COUNT(*), 0), 2) AS official_share_pct
FROM main.fct_matches AS f
JOIN main.dim_date AS d ON f.date_id = d.date_id
JOIN main.dim_team AS home_t ON f.home_team_id = home_t.team_id
JOIN main.dim_team AS away_t ON f.away_team_id = away_t.team_id
JOIN main.dim_tournament AS tr ON f.tournament_id = tr.tournament_id
JOIN main.dim_location AS l ON f.location_id = l.location_id
WHERE 1 = 1
    [[AND d.year = {{annee}}]]
    [[AND d.decade = {{decennie}}]]
    [[AND (home_t.official_team_name = {{equipe}} OR away_t.official_team_name = {{equipe}})]]
    [[AND tr.tournament_name = {{tournoi}}]]
    [[AND l.country = {{pays}}]]
    -- [[AND (home_t.confederation = {{confederation}} OR away_t.confederation = {{confederation}})]]
    -- [[AND (home_t.continent = {{continent}} OR away_t.continent = {{continent}})]]
GROUP BY d.decade
ORDER BY d.decade;
```

### KPI 04 — Ratio de victoires par équipe (hors tirs au but)
*Visuel : Barres horizontales Top 20 / tableau triable (`>= 50` matchs). Sans filtre FIFA, des sélections régionales (ex. Jersey, Basque Country) apparaissent en tête.*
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
    ROUND(COUNT(*) FILTER (WHERE tm.is_win) * 1.0 / NULLIF(COUNT(*), 0), 4) AS win_ratio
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
    -- [[AND dt.confederation = {{confederation}}]]
    -- [[AND dt.continent = {{continent}}]]
GROUP BY dt.official_team_name
HAVING COUNT(*) >= 50
ORDER BY win_ratio DESC, matches_played DESC, dt.official_team_name ASC
LIMIT 20;
```

### KPI 05 — Réussite aux tirs au but par équipe (`%`)
*Visuel : Tableau / barres horizontales affichant `shootout_win_rate_pct` ET `shootouts_played` (`>= 5` séances).*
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
    ROUND(COUNT(*) FILTER (WHERE ts.won_shootout) * 100.0 / NULLIF(COUNT(*), 0), 2) AS shootout_win_rate_pct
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
    -- [[AND dt.confederation = {{confederation}}]]
    -- [[AND dt.continent = {{continent}}]]
GROUP BY dt.official_team_name
HAVING COUNT(*) >= 5
ORDER BY shootout_win_rate_pct DESC, shootouts_played DESC, dt.official_team_name ASC
LIMIT 25;
```

### KPI 06 — Proportion de buts tardifs (`+75'`)
> **Limite de couverture** : basé uniquement sur les `15 540` matchs documentés dans `goalscorers.csv` (`47 660` buts à minute connue, du `1916-07-02` au `2026-07-19`, sur `49 945` matchs au total).

*Visuel : Courbe par décennie (`late_goals_pct`).*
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
JOIN main.dim_team AS home_t ON f.home_team_id = home_t.team_id
JOIN main.dim_team AS away_t ON f.away_team_id = away_t.team_id
JOIN main.dim_tournament AS tr ON f.tournament_id = tr.tournament_id
JOIN main.dim_location AS l ON f.location_id = l.location_id
WHERE f.is_goalscorers_documented = TRUE
    [[AND d.year = {{annee}}]]
    [[AND d.decade = {{decennie}}]]
    [[AND (home_t.official_team_name = {{equipe}} OR away_t.official_team_name = {{equipe}})]]
    [[AND tr.tournament_name = {{tournoi}}]]
    [[AND l.country = {{pays}}]]
    -- [[AND (home_t.confederation = {{confederation}} OR away_t.confederation = {{confederation}})]]
    -- [[AND (home_t.continent = {{continent}} OR away_t.continent = {{continent}})]]
GROUP BY d.decade
HAVING SUM(f.goals_with_known_minute_count) > 0
ORDER BY d.decade;
```

### KPI 07 — Pourcentage de matchs nuls (`%`)
*Visuel : Courbe multi-séries par décennie et `tournament_type`.*
```sql
SELECT
    d.decade,
    tr.tournament_type,
    COUNT(*) FILTER (WHERE f.is_draw) AS draw_matches,
    COUNT(*) AS total_matches,
    ROUND(COUNT(*) FILTER (WHERE f.is_draw) * 100.0 / NULLIF(COUNT(*), 0), 2) AS draw_rate_pct
FROM main.fct_matches AS f
JOIN main.dim_date AS d ON f.date_id = d.date_id
JOIN main.dim_team AS home_t ON f.home_team_id = home_t.team_id
JOIN main.dim_team AS away_t ON f.away_team_id = away_t.team_id
JOIN main.dim_tournament AS tr ON f.tournament_id = tr.tournament_id
JOIN main.dim_location AS l ON f.location_id = l.location_id
WHERE 1 = 1
    [[AND d.year = {{annee}}]]
    [[AND d.decade = {{decennie}}]]
    [[AND (home_t.official_team_name = {{equipe}} OR away_t.official_team_name = {{equipe}})]]
    [[AND tr.tournament_name = {{tournoi}}]]
    [[AND l.country = {{pays}}]]
    -- [[AND (home_t.confederation = {{confederation}} OR away_t.confederation = {{confederation}})]]
    -- [[AND (home_t.continent = {{continent}} OR away_t.continent = {{continent}})]]
GROUP BY d.decade, tr.tournament_type
ORDER BY d.decade, tr.tournament_type;
```

### KPI 08 — Différence moyenne de buts domicile/extérieur
*Visuel : Double courbe par décennie (`avg_goal_differential` vs `avg_goal_diff_non_neutral`).*
```sql
SELECT
    d.decade,
    COUNT(*) AS total_matches,
    ROUND(AVG(f.goal_differential), 3) AS avg_goal_differential,
    ROUND(AVG(f.goal_differential) FILTER (WHERE NOT f.is_neutral), 3) AS avg_goal_diff_non_neutral
FROM main.fct_matches AS f
JOIN main.dim_date AS d ON f.date_id = d.date_id
JOIN main.dim_team AS home_t ON f.home_team_id = home_t.team_id
JOIN main.dim_team AS away_t ON f.away_team_id = away_t.team_id
JOIN main.dim_tournament AS tr ON f.tournament_id = tr.tournament_id
JOIN main.dim_location AS l ON f.location_id = l.location_id
WHERE 1 = 1
    [[AND d.year = {{annee}}]]
    [[AND d.decade = {{decennie}}]]
    [[AND (home_t.official_team_name = {{equipe}} OR away_t.official_team_name = {{equipe}})]]
    [[AND tr.tournament_name = {{tournoi}}]]
    [[AND l.country = {{pays}}]]
    -- [[AND (home_t.confederation = {{confederation}} OR away_t.confederation = {{confederation}})]]
    -- [[AND (home_t.continent = {{continent}} OR away_t.continent = {{continent}})]]
GROUP BY d.decade
ORDER BY d.decade;
```

---

## 6. État réel de l'installation locale (vérifié)

* **Instance Metabase active** : `v0.65.2` sur **`http://localhost:3000`** (lancée via `<dossier_metabase>\start_metabase.ps1` avec `JRE 21` portable, hors du dépôt Git).
* **Base connectée** : `International Football History (DuckDB RO)` (`id=2`), driver `duckdb.metabase-driver.jar 2.0.1.0`, mode **`read_only = true`**.
* **Tableau de bord créé** : *Histoire du Football International (1872–2026)* (`/dashboard/2`) :
  * **16 tuiles** : 4 bandeaux narratifs Markdown, 4 cartes scalaires exécutives et **8 visualisations KPI**.
  * **12 / 12 requêtes vérifiées en direct** via l'API Metabase (résultats identiques à `dev.duckdb` : `49 945` matchs, `50,73 %` domicile, `2,94` buts/match, `36,57 %` amicaux, etc.).
  * **5 / 5 filtres globaux testés en direct** (`annee=2022 → 970`, `decennie=2020 → 6 539`, `tournoi='FIFA World Cup' → 1 068`, `pays='Morocco' → 518`, `equipe='Morocco' → 625`).
  * **Correction SQL importante (DuckDB 2.0)** : l'alias `at` est désormais un mot réservé sous DuckDB 2.0 (`Parser Error: syntax error at or near "at"`). Il a été remplacé par `away_t` (et `ht` par `home_t`) dans les cartes Metabase et dans ce guide.
* **Identifiants locaux** : non stockés dans Git par sécurité (fournis localement lors de la configuration).
