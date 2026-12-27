# Support de soutenance — Histoire du football international en données (1872–2026)

*Module BI — Master IA 2026 | Binôme : **NRHIRA Salma** (Partie 2 : Analytics, Metabase & Restitution) & **BIBA Nouaman** (Partie 1 : Data Engineering & Data Quality)*  
*Outils vérifiés : **dbt-core 1.12.8**, **dbt-duckdb 1.12.0**, **DuckDB 2.0.1** (base locale `dev.duckdb`), **Metabase** (configuration & guide dans [`docs/METABASE_DASHBOARD.md`](METABASE_DASHBOARD.md))*  
*Support de présentation (15 min) : [`docs/SLIDES_SOUTENANCE.md`](SLIDES_SOUTENANCE.md)*

---

## 1. Problématique et objectifs du projet

* **Contexte** : plus de 154 ans de matchs internationaux officiels et amicaux depuis Écosse–Angleterre (`30 novembre 1872`) jusqu'au `6 octobre 2026`, soit **49 945 rencontres** et **16 535 dates distinctes**.
* **Problématique métier** : *Comment les contextes géopolitiques, l'avantage du terrain et les approches tactiques ont-ils influencé le football international depuis 1872, et quelles grandes tendances l'analyse historique permet-elle d'identifier ?*
* **Publics cibles** :
  * **Principal** : médias et journalistes sportifs (analyses historiques avant-match, séries temporelles, performances aux tirs au but).
  * **Secondaire** : confédérations et fédérations (équilibre compétitions officielles vs amicaux, évolution offensive/défensive, dynamique des fins de match).
* **Objectifs techniques** : construire un pipeline **ELT** reproductible et testé avec **dbt-core** sur **DuckDB**, aboutissant à un **schéma en étoile Kimball** qui alimente les **8 requêtes analytiques (`analyses/`)** et le **dashboard Metabase**.

---

## 2. Architecture globale : `RAW → STAGING → INTERMEDIATE → MARTS → ANALYSES`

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
                                                       │
                                                       ▼
                                               [ANALYSES : 8 KPIs SQL compilés]
                                                       │
                                                       ▼
                                               [BI : Dashboard Metabase (lecture seule)]
```

### Rôle de chaque couche
* **RAW (`schema: raw`, [`models/staging/_sources.yml`](../models/staging/_sources.yml))** : tables brutes chargées sans altération dans DuckDB et déclarées avec `source()`. Les petits référentiels (`former_names.csv`, `team_confederations.csv`) utilisent `dbt seed`.
* **STAGING (`models/staging/`, matérialisé en `view`)** : 1 vue par source. Standardisation des noms de colonnes, `TRIM`, typage strict (`DATE`, `INTEGER`, `BOOLEAN`), conversion des chaînes `'NA'` en `NULL` (`TRY_CAST(NULLIF(TRIM(minute), 'NA') AS INTEGER)`), sans supprimer de lignes.
* **INTERMEDIATE (`models/intermediate/`, matérialisé en `table`)** : règles métier et jointures — gestion des doublons de même jour, génération d'identifiants MD5 déterministes, appariement des tirs au but avec traçabilité des écarts, agrégation des buts par match, classification des 225 tournois et normalisation des anciens noms de pays hôtes.
* **MARTS (`models/marts/`, matérialisé en `table`)** : exposition du schéma en étoile final prêt pour la couche analytique et Metabase.
* **ANALYSES (`analyses/`, 8 fichiers `kpi_01_*.sql` à `kpi_08_*.sql`)** : requêtes analytiques documentées utilisant `ref()`, compilées via `dbt compile` et vérifiées sur `dev.duckdb`.

---

## 3. Rôle de dbt et de DuckDB

* **DuckDB (`2.0.1`)** : moteur analytique **OLAP** orienté colonnes, embarqué dans un fichier local (`dev.duckdb`) sans serveur à administrer. Permet d'exécuter les agrégations et jointures analytiques sur ~50 000 matchs en quelques millisecondes.
* **dbt-core (`1.12.8`) + `dbt-duckdb` (`1.12.0`)** : orchestre le **T (Transform)** du pipeline ELT :
  * Résolution automatique des dépendances (`source()` et `ref()`) et construction du DAG.
  * Matérialisation déclarative (`view` en staging, `table` en intermediate et marts).
  * Qualité automatisée via **139 tests** (`unique`, `not_null`, `accepted_values`, `relationships` et test singulier métier dans `tests/`) — **160/160 succès** lors de `dbt build`.
  * Compilation des **8 requêtes analytiques** (`dbt compile` : 8 analyses détectées et compilées sans erreur).
  * Documentation et lignage interactif via `dbt docs generate` / `dbt docs serve`.

---

## 4. Schéma en étoile

* **Table de faits : `fct_matches` (49 945 lignes)**
  * **Granularité stricte** : 1 ligne = 1 match international disputé entre deux sélections.
  * **Clé primaire** : `match_id` (`MD5(match_date|home_team|away_team|match_occurrence_num)`).
  * **Clés étrangères** : `date_id` → `dim_date`, `home_team_id` / `away_team_id` / `shootout_winner_team_id` (nullable) → `dim_team` (**role-playing**), `tournament_id` → `dim_tournament`, `location_id` → `dim_location`.
  * **Mesures & indicateurs** : `home_score`, `away_score`, `total_goals`, `goal_differential`, `is_home_win`, `is_away_win`, `is_draw`, `is_neutral`, `has_shootout`, `is_goalscorers_documented`, `recorded_goals_count`, `goals_with_known_minute_count`, `late_goals_after_75_count`, plus drapeaux d'audit (`is_same_day_duplicate_pair`, `is_shootout_on_non_draw`).
* **Dimensions** :
  * `dim_date` (**16 535** lignes) : `date_id`, `full_date`, `day`, `month`, `month_name`, `year`, `decade`, `era` *(6 ères historiques de `1872-1929` à `2010-présent`)*.
  * `dim_team` (**337** lignes) : `team_id`, `official_team_name`, `former_team_name` *(agrégé pour 28 équipes)*, `confederation`, `continent` *(prêts pour la fusion de la branche `feat/enrichment-quality-tests`, actuellement `NULL` sur cette branche)*.
  * `dim_tournament` (**225** lignes) : `tournament_id`, `tournament_name`, `tournament_type` (`Amical`, `Mondial`, `Régional`), `is_official`.
  * `dim_location` (**3 166** lignes) : `location_id`, `city`, `country` *(pays hôte normalisé via `former_names`)*, `is_neutral`.

---

## 5. Les 8 KPIs : requêtes `analyses/`, résultats et enseignements métier

| KPI | Fichier SQL (`analyses/`) | Résultat global vérifié | Enseignement métier clé (tiré des données) |
| :--- | :--- | :---: | :--- |
| **01 – Avantage du domicile** | [`kpi_01_home_advantage.sql`](../analyses/kpi_01_home_advantage.sql) | **50,73 %** (`18 603 / 36 669` non neutres) | Stabilité remarquable depuis 1960 : de **49,05 %** (1980) à **52,24 %** (1960), **50,88 %** dans les années 2020. |
| **02 – Moyenne de buts/match** | [`kpi_02_avg_goals_per_match.sql`](../analyses/kpi_02_avg_goals_per_match.sql) | **2,94** (`146 777 / 49 945`) | Forte baisse de **5,58** (1880) et **4,34** (1940) vers un creux à **2,53** (1980), puis stabilisation à **2,73–2,80** depuis 1990. |
| **03 – Part des matchs amicaux** | [`kpi_03_friendly_matches_share.sql`](../analyses/kpi_03_friendly_matches_share.sql) | **36,57 %** (`18 263 / 49 945`) | Chute structurelle de **63,30 %** (1920) et **54,13 %** (1950) à **25,11 %** dans les années 2020 (**74,89 %** d'officiels). |
| **04 – Ratio de victoires** | [`kpi_04_team_win_ratio.sql`](../analyses/kpi_04_team_win_ratio.sql) | **0,3865** global (`38 604 / 99 890`) | Sur `>= 500` matchs : Brésil (**0,6345**), Espagne (**0,5937**), Allemagne (**0,5794**), Angleterre (**0,5753**), Iran (**0,5707**). Repères : France (**0,5132**), Maroc (**0,4976**). |
| **05 – Tirs au but** | [`kpi_05_shootout_success_rate.sql`](../analyses/kpi_05_shootout_success_rate.sql) | **50,00 %** (`699` séances ; **53,51 %** domicile) | Sur `>= 10` séances : Indonésie (**84,62 %**, 11/13), Arabie saoudite (**81,82 %**, 9/11), Guinée (**80,00 %**, 8/10), Argentine (**65,22 %**, 15/23). Pays-Bas : **18,18 %** (2/11). |
| **06 – Buts tardifs (`+75'`)** | [`kpi_06_late_goals_after_75.sql`](../analyses/kpi_06_late_goals_after_75.sql) | **22,04 %** (`10 505 / 47 660`) | Hausse nette de **16,00 %** (1920) et **18,09 %** (1950) à **23,97 %** (2010) et **23,61 %** (2020), avec une couverture passée de **5,45 %** (1910) à **42,91 %** (2020). |
| **07 – Pourcentage de nuls** | [`kpi_07_draw_percentage.sql`](../analyses/kpi_07_draw_percentage.sql) | **22,71 %** (`11 341 / 49 945`) | Pic dans les années **1980** (**26,22 %** hors neutre). Les **amicaux** font plus de nuls (**25,08 %**) que le **Régional** (**21,49 %**) et le **Mondial** (**21,03 %**). |
| **08 – Diff. de buts moyenne** | [`kpi_08_avg_goal_differential.sql`](../analyses/kpi_08_avg_goal_differential.sql) | **+0,573** (`+0,673` hors neutre) | Effet de structure clé : l'écart global baisse (**+0,866** en 1940 → **+0,484** en 2020) surtout car la part des matchs neutres passe de **12,52 %** (1920) à **33,34 %** (2020). Hors neutre, l'écart reste à **+0,660** en 2020 (vs **+0,133** sur terrain neutre). |

### Synthèse des enseignements par ère (`dim_date.era`)
| Ère | Matchs | Buts/match | Nuls (%) | Victoire dom. hors neutre (%) |
| :--- | :---: | :---: | :---: | :---: |
| `1872-1929 (Pionniers)` | 1 426 | 4,11 | 16,97 % | 49,57 % |
| `1930-1945 (Pré-1945)` | 1 375 | 4,35 | 16,36 % | 52,98 % |
| `1946-1969 (Après-guerre)` | 5 165 | 3,73 | 18,63 % | 51,44 % |
| `1970-1989 (Ère moderne)` | 9 158 | 2,73 | 24,19 % | 50,16 % |
| `1990-2009 (Mondialisation)` | 16 482 | 2,79 | 23,78 % | 50,79 % |
| `2010-présent (Ère contemporaine)` | 16 339 | 2,73 | 23,12 % | 50,67 % |

---

## 6. Choix techniques et difficultés rencontrées

1. **Doublon naturel sur `(date, home_team, away_team)`** : le `1974-02-17`, deux matchs opposent *Tahiti* et *New Caledonia* (`1-2` et `2-1`). Solution : conservation des deux matchs et numérotation via `ROW_NUMBER()` (`match_occurrence_num`) incluse dans le hash MD5 de `match_id` (`is_same_day_duplicate_pair = TRUE`).
2. **Valeurs `'NA'` en chaîne texte dans `goalscorers.csv`** : `254` minutes et `44` buteurs valent `'NA'`, forçant DuckDB à typer `minute` en `VARCHAR`. Solution : `TRY_CAST(NULLIF(TRIM(minute), 'NA') AS INTEGER)` en staging.
3. **Interdiction du `SELECT DISTINCT` aveugle sur `goalscorers`** : `45` groupes de lignes identiques (`79` lignes excédentaires, `124` lignes concernées au total, dont `10` groupes avec buteur et minute connus et `35` impliquant `'NA'`) ; nous avons donc tout conservé dans `int_goalscorers_by_match`.
4. **Sémantique des buts contre son camp (`own_goal = TRUE`)** : la colonne `team` indique l'équipe **bénéficiaire** du but.
5. **Anomalies d'appariement dans `shootouts.csv`** : `1` séance sur `700` (`2011-06-29 Saare County vs Åland Islands`) ne joint pas sur `results` (match daté du `2011-06-26` et inversé) ; `37` séances portent sur un match au score du jour non nul (`is_shootout_on_non_draw = TRUE`).
6. **Usage réel de `former_names.csv`** : normalise `dim_location.country` (ex. *Soviet Union*, *Swaziland*, *Zaïre*) et renseigne `dim_team.former_team_name` pour **28** équipes.
7. **Rôles multiples (`role-playing`)** : `fct_matches` référence trois fois `dim_team` (`home_team_id`, `away_team_id`, `shootout_winner_team_id`).
8. **Granularité de KPI 06 vs `fct_matches`** : pré-agrégation des compteurs de buts (`late_goals_after_75_count`, `goals_with_known_minute_count`) au grain match pour préserver l'additivité sans dupliquer les lignes de faits.
9. **Biais des sélections non-FIFA sur KPI 04 et KPI 05** : sans filtre `confederation` ni seuil élevé, *Jersey* (`0,6511`, 235 matchs) devance le *Brésil* (`0,6345`, 1 067 matchs) et *Padania* (`100 %`, 6/6) arrive #1 aux tirs au but. Nous documentons ces seuils (`>= 50` / `>= 500` pour KPI 04, `>= 5` / `>= 10` pour KPI 05) et préparons les filtres `confederation` et `continent`.
10. **Verrouillage DuckDB** : connexion Metabase en mode **lecture seule** (`read_only`) obligatoire pour ne pas bloquer `dbt build`.

---

## 7. Limites des données et pistes d'amélioration

* **Enrichissement externe sur la branche partenaire** : sur `feat/kpi-analyses-metabase-docs`, `confederation` et `continent` restent à `NULL` jusqu'à la fusion de `feat/enrichment-quality-tests`.
* **Couverture partielle des buteurs** : `goalscorers.csv` (`1916-07-02` → `2026-07-19`) couvre `15 540` matchs sur `49 945` (`31,1 %`) et `254` minutes manquent (`47 660` minutes connues).
* **Classification des tournois** : `Friendly` = non officiel ; `5` tournois portant *Friendship* (`106` matchs au total : *African Friendship Games* `55`, *United Arab Emirates Friendship Tournament* `31`, *Beijing International Friendship Tournament* `10`, *International Friendship Championship* `6`, *Guangzhou International Friendship Tournament* `4`) restent classés `Régional`.
* **Pistes d'évolution** : ajouter une table de faits `fct_goals` (grain but) pour les meilleurs buteurs et types de buts (penalties, csc), intégrer les classements FIFA historiques et automatiser le rafraîchissement CI.

---

## 8. Scénario de démonstration en direct (15 minutes — voir `SLIDES_SOUTENANCE.md`)

1. **0:00 – 1:30** | Contexte, problématique métier et publics cibles.
2. **1:30 – 5:00** | Sources, architecture ELT, `dbt build` (**160/160 PASS**) et `dbt docs serve` (graphe de lignage).
3. **5:00 – 10:00** | Parcours analytique des **8 KPIs** compilés dans `analyses/` (focus sur le creux offensif de 1980, l'effet terrain neutre de KPI 08, la chute des amicaux et les biais non-FIFA).
4. **10:00 – 12:30** | Démonstration Metabase en lecture seule sur `dev.duckdb` : filtres `annee`, `decennie`, `equipe` (ex. *Morocco* / *Brazil*), `tournoi`, `pays`. *(Plan B hors ligne : exécution directe des requêtes `analyses/kpi_0*.sql` sur DuckDB.)*
5. **12:30 – 15:00** | Limites de couverture, gouvernance Git (2 branches séparées) et perspectives (`confederation` / `continent`, `fct_goals`).
