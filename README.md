# Projet BI — Histoire du football international (1872–2026)

Solution décisionnelle ELT construite avec **dbt-core** et **DuckDB** pour analyser plus de 154 ans de football international (**49 945 matchs** du `30 novembre 1872` au `6 octobre 2026`), réalisée dans le cadre du module BI (Master IA 2026) — Binôme : **NRHIRA Salma** *(Partie 2 : Analytics, Metabase & Restitution)* & **BIBA Nouaman** *(Partie 1 : Data Engineering & Data Quality)*.

---

## 1. Objectif et problématique métier

**Problématique** : comment les contextes géopolitiques, l'avantage du terrain et les approches tactiques ont-ils influencé le football international depuis le premier match officiel (Écosse–Angleterre, 30 novembre 1872) ?

**Publics cibles** :
* Médias et journalistes sportifs (analyses avant-match, tendances historiques, tirs au but).
* Confédérations et fédérations (évolution du caractère offensif du jeu, part des matchs amicaux vs officiels, dynamique des fins de match).

---

## 2. Architecture ELT : `RAW → STAGING → INTERMEDIATE → MARTS → ANALYSES`

```text
[CSV Kaggle dans seeds/]
   ├── results.csv (49 945) ──┐
   ├── goalscorers.csv (47 914)┼──(import DuckDB)──▶ Schéma RAW (raw_results, raw_goalscorers, raw_shootouts)
   ├── shootouts.csv (700) ────┘                           │
   ├── former_names.csv (36) ──(dbt seed)                  ▼
   └── team_confederations.csv (337)                 STAGING (4 vues)
                                                           │  stg_results, stg_goalscorers,
                                                           │  stg_shootouts, stg_former_names
                                                           ▼
                                                     INTERMEDIATE (7 tables)
                                                           │  int_matches_base, int_shootouts_matched,
                                                           │  int_goalscorers_by_match, int_matches_enriched,
                                                           │  int_tournaments_classified, int_teams_prepared,
                                                           │  int_locations_prepared
                                                           ▼
                                                     MARTS — Schéma en étoile (5 tables)
                                                        ├── fct_matches (49 945 matchs)
                                                        ├── dim_date (16 535 dates)
                                                        ├── dim_team (337 équipes)
                                                        ├── dim_tournament (225 tournois)
                                                        └── dim_location (3 166 lieux)
                                                           │
                                                           ▼
                                                     ANALYSES (8 requêtes KPI SQL compilées)
                                                           │
                                                           ▼
                                                     METABASE (lecture seule sur dev.duckdb)
```

### Détail des couches
1. **RAW (`schema: raw`, déclaré dans [`models/staging/_sources.yml`](models/staging/_sources.yml))** : tables brutes `raw_results`, `raw_goalscorers`, `raw_shootouts` importées depuis les CSV sans altération.
2. **STAGING (`models/staging/`, matérialisé en `view`)** : typage strict (`DATE`, `INTEGER`, `BOOLEAN`), `TRIM`, échappement de mots réservés (`"current"`), conversion des `'NA'` en `NULL` (`TRY_CAST(NULLIF(TRIM(minute), 'NA') AS INTEGER)`).
3. **INTERMEDIATE (`models/intermediate/`, matérialisé en `table`)** : gestion du doublon du `1974-02-17` (*Tahiti vs New Caledonia*) via `match_occurrence_num`, appariement des `700` séances de tirs au but (`699` appariées, `1` écart tracé), agrégation des buts par match, classification des `225` tournois (`Amical`, `Mondial`, `Régional`) et normalisation des anciens noms de pays hôtes.
4. **MARTS (`models/marts/`, matérialisé en `table`)** : schéma en étoile Kimball avec **role-playing** sur `dim_team` (`home_team_id`, `away_team_id`, `shootout_winner_team_id`).
5. **ANALYSES (`analyses/`)** : **8 requêtes analytiques SQL** documentées (`kpi_01_*.sql` à `kpi_08_*.sql`), adossées aux modèles marts via `ref()` et compilées avec `dbt compile`.

---

## 3. Sources de données

Source principale : dataset Kaggle *International football results from 1872 to 2017* (Mart Jürisoo, mis à jour jusqu'en octobre 2026) :
* [`seeds/results.csv`](seeds/results.csv) : **49 945** matchs (`1872-11-30` → `2026-10-06`).
* [`seeds/goalscorers.csv`](seeds/goalscorers.csv) : **47 914** buts (`1916-07-02` → `2026-07-19`, couverture partielle : **15 540** matchs).
* [`seeds/shootouts.csv`](seeds/shootouts.csv) : **700** séances de tirs au but (`1967-08-22` → `2026-10-05`, **699** appariées).
* [`seeds/former_names.csv`](seeds/former_names.csv) : **36** changements historiques de noms de sélections/pays.
* [`seeds/team_confederations.csv`](seeds/team_confederations.csv) : référentiel préparé pour `confederation` / `continent` (**337** équipes ; enrichissement géré sur la branche `feat/enrichment-quality-tests`).

---

## 4. Technologies et documentation

* **Python** `3.11+` / `3.13+` (environnement virtuel local ignoré par Git : `.venv/` ou `db_env/`)
* **dbt-core** `1.12.8` & **dbt-duckdb** `1.12.0` *(vérifiés localement sur cette branche)*
* **DuckDB** `2.0.1` (base locale `dev.duckdb`, **non commitée**)
* **Metabase** `v0.65.2` + driver DuckDB `2.0.1.0` — guide complet dans [`docs/METABASE_DASHBOARD.md`](docs/METABASE_DASHBOARD.md)
* **Support de soutenance** : [`docs/SOUTENANCE.md`](docs/SOUTENANCE.md)
* **Slides de présentation (15 min)** : [`docs/SLIDES_SOUTENANCE.md`](docs/SLIDES_SOUTENANCE.md)

---

## 5. Installation et exécution

### Prérequis
* Python 3.11+
* Un profil dbt `~/.dbt/profiles.yml` configuré pour `projet_bi` :
```yaml
projet_bi:
  outputs:
    dev:
      type: duckdb
      path: dev.duckdb
      threads: 1
  target: dev
```

### Étapes de reproduction
Depuis la racine du dépôt `international-football-history-bi-` :

1. **Créer et activer un environnement virtuel, puis installer les dépendances** :
   ```powershell
   python -m venv .venv
   .\.venv\Scripts\Activate.ps1
   pip install dbt-core dbt-duckdb duckdb
   ```
2. **Créer le schéma `raw` et charger les 3 tables brutes dans `dev.duckdb`** :
   ```powershell
   @'
   import duckdb
   con = duckdb.connect('dev.duckdb')
   con.execute("CREATE SCHEMA IF NOT EXISTS raw")
   for t, p in [
       ('raw_results', 'seeds/results.csv'),
       ('raw_goalscorers', 'seeds/goalscorers.csv'),
       ('raw_shootouts', 'seeds/shootouts.csv'),
   ]:
       con.execute(f"CREATE OR REPLACE TABLE raw.{t} AS SELECT * FROM read_csv_auto('{p}', header=true)")
   con.close()
   '@ | python -
   ```
3. **Exécuter le pipeline dbt (5 seeds, 16 modèles, 139 tests — 160 validations)** :
   ```powershell
   dbt build
   ```
   *(Astuce Windows : si une politique de contrôle d'application bloque `dbt.exe`, utiliser `python -m dbt.cli.main build`.)*
4. **Compiler les 8 requêtes analytiques (`analyses/`)** :
   ```powershell
   dbt compile
   ```
5. **Générer et consulter la documentation (Lineage Graph)** :
   ```powershell
   dbt docs generate
   dbt docs serve
   ```

---

## 6. Catalogue des 8 KPIs (`analyses/`)

| KPI | Requête SQL | Formule métier | Résultat global vérifié |
| :--- | :--- | :--- | :---: |
| **KPI 01** | [`kpi_01_home_advantage.sql`](analyses/kpi_01_home_advantage.sql) | `Victoires domicile (non neutres) / Matchs non neutres × 100` | **50,73 %** *(18 603 / 36 669)* |
| **KPI 02** | [`kpi_02_avg_goals_per_match.sql`](analyses/kpi_02_avg_goals_per_match.sql) | `SUM(total_goals) / COUNT(*)` | **2,94** *(146 777 / 49 945)* |
| **KPI 03** | [`kpi_03_friendly_matches_share.sql`](analyses/kpi_03_friendly_matches_share.sql) | `Matchs non officiels ('Friendly') / Total matchs × 100` | **36,57 %** *(18 263 / 49 945)* |
| **KPI 04** | [`kpi_04_team_win_ratio.sql`](analyses/kpi_04_team_win_ratio.sql) | `Victoires (hors tirs au but) / Matchs disputés` | **0,3865** *(global, 99 890 part.)* |
| **KPI 05** | [`kpi_05_shootout_success_rate.sql`](analyses/kpi_05_shootout_success_rate.sql) | `Séances gagnées / Séances disputées × 100` | **50,00 %** *(699 séances)* |
| **KPI 06** | [`kpi_06_late_goals_after_75.sql`](analyses/kpi_06_late_goals_after_75.sql) | `Buts > 75e min / Buts avec minute connue × 100` | **22,04 %** *(10 505 / 47 660)* |
| **KPI 07** | [`kpi_07_draw_percentage.sql`](analyses/kpi_07_draw_percentage.sql) | `Matchs nuls / Total matchs × 100` | **22,71 %** *(11 341 / 49 945)* |
| **KPI 08** | [`kpi_08_avg_goal_differential.sql`](analyses/kpi_08_avg_goal_differential.sql) | `AVG(home_score - away_score)` | **+0,573** *(+0,673 hors neutre)* |

### Principaux enseignements métier
* **Professionnalisation du calendrier** : la part des amicaux recule de **63,30 %** (1920) à **25,11 %** (2020).
* **Point d'inflexion des années 1980** : creux offensif (**2,53** buts/match) et pic de matchs nuls (**26,22 %** hors terrain neutre), avant une stabilisation autour de **2,73–2,80** buts/match.
* **Avantage du terrain persistant** : taux de victoire à domicile stable autour de **50,73 %** ; la baisse apparente de KPI 08 global (**+0,866 → +0,484**) s'explique en grande partie par la montée des matchs sur terrain neutre (**12,52 %** en 1920 → **33,34 %** en 2020), car hors terrain neutre l'écart reste à **+0,660** en 2020.
* **Fins de match plus prolifiques** : la part de buts tardifs (`+75'`) progresse de **16,00 %** (1920) à **23,61 %** (2020) sur le périmètre documenté.

### Limites connues des données
* `goalscorers.csv` couvre uniquement **15 540 matchs sur 49 945** (**31,1 %**, depuis le `1916-07-02`) et contient **254 minutes `'NA'`**.
* `1` séance de `shootouts.csv` (`2011-06-29 Saare County vs Åland Islands`) n'a pas de correspondance exacte dans `results.csv` (`37` séances portent sur un match non nul).
* `dim_team` inclut des sélections non-FIFA / historiques (*Jersey*, *Basque Country*, *Padania*, etc.) — filtres `confederation` / `continent` préparés pour activation après fusion de `feat/enrichment-quality-tests`.

---

## 7. Organisation Git (travail en binôme)

* **`feat/enrichment-quality-tests`** *(Nouaman — Partie 1)* : enrichissement `team_confederations.csv`, licences/sources, tests de qualité et macros.
* **`feat/kpi-analyses-metabase-docs`** *(Salma — Partie 2)* : `analyses/`, configuration Metabase, `docs/METABASE_DASHBOARD.md`, `docs/SOUTENANCE.md`, `docs/SLIDES_SOUTENANCE.md`, `README.md`.
* Les artefacts locaux (`dev.duckdb`, `target/`, `logs/`, `.venv/`, `db_env/`) ne sont jamais commités.
