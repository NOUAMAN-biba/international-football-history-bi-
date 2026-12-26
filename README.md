# Projet BI — Histoire du football international (1872–2026)

Solution décisionnelle ELT construite avec **dbt-core** et **DuckDB** pour analyser plus de 150 ans de football international (49 945 matchs de 1872 à 2026), réalisée dans le cadre du module BI (Master IA 2026) — Binôme : **NRHIRA Salma** & **BIBA Nouaman**.

---

## 1. Objectif et problématique métier

**Problématique** : comment les contextes géopolitiques, l'avantage du terrain et les approches tactiques ont-ils influencé le football international depuis le premier match officiel (Écosse–Angleterre, 30 novembre 1872) ?

**Publics cibles** :
* Médias et journalistes sportifs (analyses avant-match, tendances historiques, tirs au but).
* Confédérations et fédérations (évolution du caractère offensif du jeu, part des matchs amicaux vs officiels).

---

## 2. Architecture ELT : `RAW → STAGING → INTERMEDIATE → MARTS`

```text
[CSV Kaggle dans seeds/]
   ├── results.csv (49 945) ──┐
   ├── goalscorers.csv (47 914)┼──(import DuckDB)──▶ Schéma RAW (raw_results, raw_goalscorers, raw_shootouts)
   ├── shootouts.csv (700) ────┘                           │
   ├── former_names.csv (36) ──(dbt seed)                  ▼
   └── team_confederations.csv (337, à compléter)    STAGING (vues)
                                                           │  stg_results, stg_goalscorers,
                                                           │  stg_shootouts, stg_former_names
                                                           ▼
                                                     INTERMEDIATE (tables)
                                                           │  int_matches_base, int_shootouts_matched,
                                                           │  int_goalscorers_by_match, int_matches_enriched,
                                                           │  int_tournaments_classified, int_teams_prepared,
                                                           │  int_locations_prepared
                                                           ▼
                                                     MARTS — Schéma en étoile (tables)
                                                        ├── fct_matches (49 945 matchs)
                                                        ├── dim_date (16 535 dates)
                                                        ├── dim_team (337 équipes)
                                                        ├── dim_tournament (225 tournois)
                                                        └── dim_location (3 166 lieux)
```

### Détail des couches
1. **RAW (`schema: raw`, déclaré dans [`models/staging/_sources.yml`](models/staging/_sources.yml))** : tables brutes `raw_results`, `raw_goalscorers`, `raw_shootouts` importées fidèlement depuis les CSV sans modification. Les petits référentiels statiques (`former_names.csv`, `team_confederations.csv`) restent gérés via `seeds/`.
2. **STAGING (`models/staging/`, matérialisé en `view`)** : typage strict (`DATE`, `INTEGER`, `BOOLEAN`), nettoyage des espaces (`TRIM`), échappement de mots réservés (`"current"`), et transformation des `'NA'` en `NULL` (`TRY_CAST(NULLIF(TRIM(minute), 'NA') AS INTEGER)` dans `stg_goalscorers`). Aucune ligne supprimée.
3. **INTERMEDIATE (`models/intermediate/`, matérialisé en `table`)** :
   * Détection du doublon de date/équipes (`1974-02-17 Tahiti vs New Caledonia`, deux matchs `1-2` et `2-1`) sans suppression, via `match_occurrence_num` et clé déterministe `match_id`.
   * Appariement des 700 séances de tirs au but (`int_shootouts_matched`) en traçant la séance non appariée (`2011-06-29 Saare County vs Åland Islands`) et les 37 tirs au but sur matchs non nuls.
   * Agrégation des statistiques de buteurs par match (`int_goalscorers_by_match`) et classification des 225 tournois (`Amical`, `Mondial`, `Régional`).
   * Normalisation des anciens noms de pays hôtes dans `int_locations_prepared` et agrégation des anciens noms d'équipes dans `int_teams_prepared`.
4. **MARTS (`models/marts/`, matérialisé en `table`)** : schéma en étoile conforme au Livrable 2 avec **role-playing** sur `dim_team` (`home_team_id`, `away_team_id`, `shootout_winner_team_id`).

---

## 3. Sources de données

Source principale : dataset Kaggle *International football results from 1872 to 2017* (Mart Jürisoo, mis à jour jusqu'en octobre 2026) :
* [`seeds/results.csv`](seeds/results.csv) : 49 945 matchs (1872–2026).
* [`seeds/goalscorers.csv`](seeds/goalscorers.csv) : 47 914 buts (1916–2026, couverture partielle : 15 540 matchs).
* [`seeds/shootouts.csv`](seeds/shootouts.csv) : 700 séances de tirs au but (1967–2026).
* [`seeds/former_names.csv`](seeds/former_names.csv) : 36 changements historiques de noms de sélections.
* [`seeds/team_confederations.csv`](seeds/team_confederations.csv) : référentiel préparé pour l'enrichissement externe `confederation` / `continent` (337 équipes, actuellement vide / `NULL` sans données fabriquées).

---

## 4. Technologies utilisées

* **Python** `3.13.13` (environnement virtuel `db_env`)
* **dbt-core** `1.12.6` et adaptateur **dbt-duckdb** `1.11.1`
* **DuckDB** `2.0.0` (base locale `dev.duckdb`)
* **Metabase** (préparé via requêtes SQL et guide de connexion dans [`docs/METABASE_DASHBOARD.md`](docs/METABASE_DASHBOARD.md))
* **Support de soutenance** : [`docs/SOUTENANCE.md`](docs/SOUTENANCE.md) (architecture, KPIs, difficultés, limites et scénario de démo)

---

## 5. Installation et exécution

### Prérequis
* Python 3.13+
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
Depuis la racine parente contenant `db_env/` et `projet_bi/` :

1. **Activer l'environnement Python** :
   ```powershell
   .\db_env\Scripts\Activate.ps1
   ```
2. **Créer le schéma `raw` et charger les 3 tables brutes dans `projet_bi/dev.duckdb`** :
   ```powershell
   @'
   import duckdb
   con = duckdb.connect('projet_bi/dev.duckdb')
   con.execute("CREATE SCHEMA IF NOT EXISTS raw")
   for t, p in [
       ('raw_results', 'projet_bi/seeds/results.csv'),
       ('raw_goalscorers', 'projet_bi/seeds/goalscorers.csv'),
       ('raw_shootouts', 'projet_bi/seeds/shootouts.csv'),
   ]:
       con.execute(f"CREATE TABLE IF NOT EXISTS raw.{t} AS SELECT * FROM read_csv_auto('{p}', header=true)")
   con.close()
   '@ | python -
   ```
3. **Exécuter le pipeline dbt (seeds, modèles et 139 tests)** :
   ```powershell
   cd projet_bi
   dbt build
   ```
4. **Générer et consulter la documentation (et le graphe de lineage)** :
   ```powershell
   dbt docs generate
   dbt docs serve
   ```

---

## 6. Catalogue des 8 KPIs (Livrable 2)

| KPI | Nom | Formule métier | Résultat global observé |
| :--- | :--- | :--- | :---: |
| **KPI 01** | Taux de victoire à domicile | `Victoires domicile (non neutres) / Matchs non neutres × 100` | **50,73 %** |
| **KPI 02** | Moyenne de buts par match | `SUM(total_goals) / COUNT(*)` | **2,94** |
| **KPI 03** | Part des matchs amicaux | `Matchs non officiels ('Friendly') / Total matchs × 100` | **36,57 %** |
| **KPI 04** | Ratio de victoires par équipe | `Victoires (hors tirs au but) / Matchs disputés` | **0,3865** *(global)* |
| **KPI 05** | Taux de réussite aux tirs au but | `Séances gagnées / Séances disputées × 100` | **50,00 %** *(699 séances)* |
| **KPI 06** | Taux de buts tardifs (`+75'`) | `Buts > 75e min / Buts avec minute connue × 100` | **22,04 %** *(10 505 / 47 660)* |
| **KPI 07** | Pourcentage de matchs nuls | `Matchs nuls / Total matchs × 100` | **22,71 %** |
| **KPI 08** | Différence de buts moyenne | `AVG(home_score - away_score)` | **+0,573** |

### Limites connues des données
* `team_confederations.csv` reste à compléter à partir de sources documentées (`confederation` et `continent` sont à `NULL` dans `dim_team`).
* `goalscorers.csv` couvre uniquement 15 540 matchs sur 49 945 (depuis 1916) et contient 254 minutes `'NA'`.
* `1` séance de `shootouts.csv` (`2011-06-29 Saare County vs Åland Islands`) ne correspond à aucun match exact dans `results.csv` (match daté du `2011-06-26` et inversé).
* `dim_team` inclut des sélections non-FIFA / historiques (ex. *Jersey*, *Guernsey*, *Padania*).
