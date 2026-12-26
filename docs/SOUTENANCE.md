# Support de soutenance — Histoire du football international en données (1872–2026)

*Module BI — Master IA 2026 | Binôme : **NRHIRA Salma** & **BIBA Nouaman***  
*Outils : **dbt-core 1.12.6**, **DuckDB 2.0.0** (`dbt-duckdb 1.11.1`), **Metabase** (requêtes SQL préparées)*

---

## 1. Problématique et objectifs du projet

* **Contexte** : plus de 150 ans de matchs internationaux officiels et amicaux depuis Écosse–Angleterre (30 novembre 1872), soit **49 945 rencontres** jusqu'en octobre 2026.
* **Problématique métier** : *Comment les contextes géopolitiques, l'avantage du terrain et les approches tactiques ont-ils influencé le football international depuis 1872, et quelles grandes tendances l'analyse historique permet-elle d'identifier ?*
* **Publics cibles** :
  * **Principal** : médias et journalistes sportifs (analyses historiques avant-match, séries temporelles, performances aux tirs au but).
  * **Secondaire** : confédérations et fédérations (équilibre compétitions officielles vs amicaux, évolution offensive/défensive).
* **Objectifs techniques** : construire un pipeline **ELT** reproductible et testé avec **dbt-core** sur **DuckDB**, aboutissant à un **schéma en étoile Kimball** qui alimente les **8 KPIs** du Livrable 2.

---

## 2. Architecture globale : `RAW → STAGING → INTERMEDIATE → MARTS`

```text
[4 CSV Kaggle + 1 seed confédérations dans seeds/]
   │
   ├── results.csv (49 945) ────┐
   ├── goalscorers.csv (47 914)─┼─▶ [RAW : dev.raw] (raw_results, raw_goalscorers, raw_shootouts)
   ├── shootouts.csv (700) ─────┘          │  déclarés en sources (_sources.yml)
   │                                       ▼
   ├── former_names.csv (36) ───(seed)─▶ [STAGING : vues]
   │                                       stg_results, stg_goalscorers,
   │                                       stg_shootouts, stg_former_names
   │                                       │
   │                                       ▼
   │                                     [INTERMEDIATE : tables]
   │                                       int_matches_base, int_shootouts_matched,
   │                                       int_goalscorers_by_match, int_matches_enriched,
   │                                       int_tournaments_classified, int_teams_prepared,
   │                                       int_locations_prepared
   │                                       │
   └── team_confederations.csv (337) ──────┼─▶ [MARTS : tables du schéma en étoile]
                                                 ├── fct_matches (49 945 lignes)
                                                 ├── dim_date (16 535 lignes)
                                                 ├── dim_team (337 lignes)
                                                 ├── dim_tournament (225 lignes)
                                                 └── dim_location (3 166 lignes)
```

### Rôle de chaque couche
* **RAW (`schema: raw`, [`models/staging/_sources.yml`](../models/staging/_sources.yml))** : tables brutes chargées sans altération dans DuckDB et déclarées avec `source()`. Les petits référentiels (`former_names.csv`, `team_confederations.csv`) utilisent `dbt seed`.
* **STAGING (`models/staging/`, matérialisé en `view`)** : 1 vue par source. Standardisation des noms de colonnes, `TRIM`, typage strict (`DATE`, `INTEGER`, `BOOLEAN`), conversion des chaînes `'NA'` en `NULL` (`TRY_CAST(NULLIF(TRIM(minute), 'NA') AS INTEGER)`), sans supprimer de lignes.
* **INTERMEDIATE (`models/intermediate/`, matérialisé en `table`)** : règles métier et jointures — gestion des doublons de même jour, génération d'identifiants MD5 déterministes, appariement des tirs au but avec traçabilité des écarts, agrégation des buts par match, classification des 225 tournois et normalisation des anciens noms de pays hôtes.
* **MARTS (`models/marts/`, matérialisé en `table`)** : exposition du schéma en étoile final prêt pour l'outil décisionnel (Metabase).

---

## 3. Rôle de dbt et de DuckDB

* **DuckDB (`2.0.0`)** : moteur analytique **OLAP** orienté colonnes, embarqué dans un fichier local (`dev.duckdb`) sans serveur à administrer. Idéal pour les agrégations et jointures analytiques sur ~50 000 matchs en quelques millisecondes.
* **dbt-core (`1.12.6`) + `dbt-duckdb` (`1.11.1`)** : orchestre le **T (Transform)** du pipeline ELT :
  * Résolution automatique des dépendances (`source()` et `ref()`) et construction du DAG.
  * Matérialisation déclarative (`view` en staging, `table` en intermediate et marts).
  * Qualité automatisée via **139 tests** (`unique`, `not_null`, `accepted_values`, `relationships` et test singulier métier dans `tests/`) exécutés par `dbt build`.
  * Documentation et lignage interactif générés via `dbt docs generate` / `dbt docs serve`.

---

## 4. Schéma en étoile (Livrable 2 implémenté)

* **Table de faits : `fct_matches` (49 945 lignes)**
  * **Granularité stricte** : 1 ligne = 1 match international disputé entre deux sélections.
  * **Clé primaire** : `match_id` (`MD5(match_date|home_team|away_team|match_occurrence_num)`).
  * **Clés étrangères** : `date_id` → `dim_date`, `home_team_id` / `away_team_id` / `shootout_winner_team_id` (nullable) → `dim_team` (**role-playing**), `tournament_id` → `dim_tournament`, `location_id` → `dim_location`.
  * **Mesures & indicateurs** : `home_score`, `away_score`, `total_goals`, `goal_differential`, `is_home_win`, `is_away_win`, `is_draw`, `is_neutral`, `has_shootout`, `is_goalscorers_documented`, `recorded_goals_count`, `goals_with_known_minute_count`, `late_goals_after_75_count`, plus drapeaux d'audit (`is_same_day_duplicate_pair`, `is_shootout_on_non_draw`).
* **Dimensions** :
  * `dim_date` (**16 535** lignes) : `date_id`, `full_date`, `day`, `month`, `month_name`, `year`, `decade`, `era` *(6 ères historiques de `1872-1929` à `2010-présent`)*.
  * `dim_team` (**337** lignes) : `team_id`, `official_team_name`, `former_team_name` *(agrégé pour 28 équipes)*, `confederation`, `continent` *(alimentés via `team_confederations`, actuellement `NULL`)*.
  * `dim_tournament` (**225** lignes) : `tournament_id`, `tournament_name`, `tournament_type` (`Amical`, `Mondial`, `Régional`), `is_official`.
  * `dim_location` (**3 166** lignes) : `location_id`, `city`, `country` *(pays hôte normalisé via `former_names`)*, `is_neutral`.

---

## 5. Les 8 KPIs : objectif, formule et interprétation

| KPI | Objectif métier | Formule SQL validée (sur `fct_matches`) | Résultat et interprétation observée |
| :--- | :--- | :--- | :--- |
| **01 – Taux de victoire à domicile** | Quantifier l'avantage du terrain hors terrains neutres. | `COUNT(*) FILTER (WHERE NOT is_neutral AND is_home_win) * 100.0 / COUNT(*) FILTER (WHERE NOT is_neutral)` | **50,73 %** (`18 603 / 36 669`). L'avantage domicile reste remarquablement stable autour de ~50 % depuis les années 1950 (`50,88 %` dans les années 2020). |
| **02 – Moyenne de buts par match** | Mesurer l'évolution offensive/défensive du jeu. | `SUM(total_goals) * 1.0 / COUNT(*)` | **2,94** (`146 777 / 49 945`). Forte baisse historique : de `5,58` (années 1880) et `4,34` (années 1940) à un creux de `2,53` (années 1980), puis stabilisation à `2,73`–`2,80` depuis 1990. |
| **03 – Part des matchs amicaux** | Étudier le poids des tournois officiels vs amicaux. | `COUNT(*) FILTER (WHERE NOT dim_tournament.is_official) * 100.0 / COUNT(*)` | **36,57 %** (`18 263 / 49 945`). En recul net dans les années 2020 (**25,11 %** contre `54 %`–`63 %` en 1920–1950) avec l'essor des ligues et qualifications officielles. |
| **04 – Ratio de victoires par équipe** | Classer la domination des sélections (hors tirs au but). | `UNION ALL` (`home_team_id` / `away_team_id`) : `COUNT(*) FILTER (WHERE is_win) * 1.0 / COUNT(*)` | **0,3865** global (`38 604 / 99 890`). Sur ≥ 500 matchs : Brésil (`0,6345`), Espagne (`0,5937`), Allemagne (`0,5794`), Angleterre (`0,5753`), Iran (`0,5707`). |
| **05 – Taux de réussite aux tirs au but** | Évaluer l'efficacité sous pression aux tirs au but. | `UNION ALL` sur `WHERE has_shootout` : `COUNT(*) FILTER (WHERE shootout_winner_team_id = team_id) * 100.0 / COUNT(*)` | **50,00 %** global (`699` séances ; `53,51 %` pour l'équipe listée à domicile). Sur ≥ 10 séances : Indonésie (`84,62 %`, 11/13), Arabie saoudite (`81,82 %`, 9/11), Guinée (`80,00 %`, 8/10). |
| **06 – Taux de buts tardifs (+75')** | Mesurer le poids des buts en fin de match. | `SUM(late_goals_after_75_count) * 100.0 / SUM(goals_with_known_minute_count)` | **22,04 %** (`10 505 / 47 660`). Progression nette de `16,00 %–18,09 %` (1920–1950) à `23,07 %–23,97 %` (2000–2020). |
| **07 – Pourcentage de matchs nuls** | Observer l'équilibre et le jeu défensif. | `COUNT(*) FILTER (WHERE is_draw) * 100.0 / COUNT(*)` | **22,71 %** (`11 341 / 49 945`). Hausse historique de `15 %–18 %` avant 1960 jusqu'à un pic à `26,12 %` dans les années 1980, puis `22,92 %` en 2020. |
| **08 – Différence de buts moyenne** | Mesurer l'écart moyen domicile vs extérieur. | `AVG(goal_differential)` | **+0,573** global (`+0,673` hors matchs neutres). Tendance à la baisse (`+0,866` en 1940 → `+0,484` en 2020), traduisant le resserrement du niveau international. |

---

## 6. Choix techniques et difficultés rencontrées

1. **Doublon naturel sur `(date, home_team, away_team)`** : le `1974-02-17`, deux matchs opposent *Tahiti* et *New Caledonia* (`1-2` et `2-1`). Solution : conservation des deux matchs et numérotation via `ROW_NUMBER()` (`match_occurrence_num`) incluse dans le hash MD5 de `match_id` (`is_same_day_duplicate_pair = TRUE`).
2. **Valeurs `'NA'` en chaîne texte dans `goalscorers.csv`** : `254` minutes et `44` buteurs valent littéralement `'NA'`, forçant DuckDB à typer `minute` en `VARCHAR`. Solution : `TRY_CAST(NULLIF(TRIM(minute), 'NA') AS INTEGER)` en staging.
3. **Interdiction du `SELECT DISTINCT` aveugle sur `goalscorers`** : `45` lignes ont toutes les colonnes identiques (deux buts inscrits la même minute), mais le compte par match correspond à 100 % à `home_score + away_score`. Nous avons donc conservé toutes les lignes lors de l'agrégation `int_goalscorers_by_match`.
4. **Sémantique des buts contre son camp (`own_goal = TRUE`)** : sur `936` csc, la colonne `team` indique l'équipe **bénéficiaire** du but (et non l'équipe du joueur).
5. **Anomalies d'appariement dans `shootouts.csv`** : `1` séance sur `700` (`2011-06-29 Saare County vs Åland Islands`) ne joint pas sur `results` (match daté du `2011-06-26` et inversé) ; `37` séances portent sur un match dont le score du jour n'est pas nul (`is_shootout_on_non_draw = TRUE`, ex. matchs aller-retour). Solution : `LEFT JOIN` conservant `699` appariements et traçant tous les cas dans `int_shootouts_matched`.
6. **Usage réel de `former_names.csv`** : `home_team` et `away_team` utilisent déjà les noms actuels (`0` ancien nom trouvé), mais `results.country` (pays hôte) contient encore `30` anciens noms (*Soviet Union* 166 fois, *Swaziland* 110, *Zaïre* 59…). `former_names` sert donc à normaliser `dim_location.country` et à documenter `dim_team.former_team_name`.
7. **Rôles multiples (`role-playing`)** : contrairement au schéma simplifié du Livrable 2 qui affichait un seul `team_id`, `fct_matches` implémente explicitement `home_team_id`, `away_team_id` et `shootout_winner_team_id` vers `dim_team`.
8. **Granularité de KPI 06 vs `fct_matches`** : pré-agrégation des compteurs de buts (`late_goals_after_75_count`, `goals_with_known_minute_count`) au niveau match pour rester fidèle à la table de faits unique du Livrable 2 sans perdre l'additivité.
9. **Verrouillage DuckDB** : connexion Metabase prévue en mode **lecture seule** (`read_only`) pour ne pas bloquer `dbt build`.

---

## 7. Limites des données et pistes d'amélioration

* **Enrichissement externe non encore peuplé** : `team_confederations.csv` contient les 337 équipes mais `confederation` et `continent` restent `NULL` (aucune donnée fabriquée). *Piste* : importer un référentiel FIFA/Wikidata (CC0) + mapping des sélections non-FIFA.
* **Couverture partielle des buteurs** : `goalscorers.csv` débute en 1916 et ne couvre que `15 540` matchs sur `49 945` (`33,8 %` des matchs avec buts). Le dénominateur du KPI 06 est donc restreint aux `47 660` buts à minute connue.
* **Classification des tournois** : basée sur des règles SQL explicites (`Friendly` = non officiel) ; `5` tournois portant *Friendship* (`109` matchs) restent classés `Régional`.
* **Sélections non-FIFA dans les classements** : `dim_team` contient des sélections régionales/historiques (*Jersey*, *Padania*, etc.), d'où l'intérêt des seuils `HAVING` et du futur filtre `confederation`.
* **Restitution Metabase** : daemon Docker Desktop arrêté lors de la préparation ; installation Metabase + chargement du driver `duckdb.metabase-driver.jar` et création des visuels restent à finaliser via [`docs/METABASE_DASHBOARD.md`](METABASE_DASHBOARD.md).
* **Pistes d'évolution** : ajouter une table de faits `fct_goals` (grain but) pour analyser les meilleurs buteurs et types de buts (penalties, csc), intégrer les classements FIFA historiques et automatiser le rafraîchissement CI.

---

## 8. Scénario de démonstration en direct (5 à 7 minutes)

1. **0:00 – 1:00 | Contexte & architecture du dépôt**
   * Présenter l'arborescence (`seeds/`, `models/staging/`, `models/intermediate/`, `models/marts/`, `tests/`) et `dbt_project.yml`.
2. **1:00 – 2:30 | Exécution & tests dbt (`dbt build`)**
   * Lancer `dbt build` dans `projet_bi/` : montrer les **160 exécutions réussies** (5 seeds, 16 modèles, **139 tests** dont les relations FK et le test métier `assert_fct_matches_score_and_outcome_consistent`).
   * Mettre en avant un test concret de qualité (gestion du doublon `1974-02-17` et nettoyage `'NA'` dans `stg_goalscorers`).
3. **2:30 – 4:00 | Documentation & lignage (`dbt docs serve`)**
   * Lancer `dbt docs serve` et ouvrir le **graphe de dépendances (Lineage Graph)** montrant le flux complet `raw` → `stg_*` → `int_*` → `fct_matches` + 4 dimensions.
   * Afficher la documentation générée de `fct_matches` et `dim_team` (role-playing).
4. **4:00 – 6:00 | Démonstration analytique / Dashboard Metabase**
   * *(Si Metabase est lancé sur `localhost:3000`)* : montrer la connexion `dev.duckdb` en lecture seule, puis parcourir le dashboard des 8 KPIs en testant les filtres interactifs (`décennie`, `équipe` ex. *Brazil* ou *Morocco*, `tournoi`, `pays`).
   * *(Alternative en secours sans Metabase)* : exécuter en direct 2–3 requêtes de [`docs/METABASE_DASHBOARD.md`](METABASE_DASHBOARD.md) sur DuckDB (ex. évolution KPI 02/03/06 par décennie et KPI 05 par équipe).
5. **6:00 – 6:30 | Conclusion, limites & pistes d'amélioration**
   * Synthétiser les découvertes clés (baisse de la part des amicaux à `25,11 %` en 2020, stabilité de l'avantage domicile à `50,73 %`, hausse des buts tardifs `+75'` de `16 %` à `24 %`), puis mentionner les limites (`goalscorers` partiel, `team_confederations.csv` à compléter) et les évolutions (`fct_goals`).
