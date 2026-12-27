# Slides de soutenance (15 minutes) — Histoire du football international (1872–2026)

*Module BI — Master IA 2026 | Binôme : **NRHIRA Salma** (Partie 2 : Analytics, Metabase & Restitution) & **BIBA Nouaman** (Partie 1 : Data Engineering & Data Quality)*  
*Durée cible : **15 minutes** (13 slides + 2 min de démonstration live) + questions du jury*

---

## Répartition du temps

| Bloc | Slides | Durée | Intervenant |
| :--- | :--- | :---: | :--- |
| Introduction & problématique | Slides 1–2 | 1 min 30 | Salma / Nouaman |
| Architecture ELT & qualité (Partie 1) | Slides 3–5 | 3 min 30 | Nouaman |
| Parcours analytique — 8 KPIs (Partie 2) | Slides 6–10 | 5 min 00 | Salma |
| Dashboard Metabase & démo live | Slide 11 | 2 min 30 | Salma |
| Enseignements métier, limites & suite | Slides 12–13 | 2 min 30 | Binôme |

---

## Slide 1 — Titre *(0:00 – 0:30)*
**Histoire du football international en données (1872–2026)**  
*Pipeline ELT reproductible (`dbt-core` + `DuckDB`) & tableau de bord décisionnel (`Metabase`)*

- **Binôme** : BIBA Nouaman & NRHIRA Salma
- **Périmètre** : **49 945 matchs** du `30 novembre 1872` au `6 octobre 2026` (**154 ans** d'histoire)
- **Visuel conseillé** : Bandeau chronologique `1872 → 2026` + logo stack `Kaggle CSV → DuckDB → dbt → Metabase`

> *Notes orales* : Accroche rapide : Écosse–Angleterre (1872) est le premier match international officiel. Notre objectif est de transformer 154 ans de résultats bruts en un outil d'aide à la décision fiable et interactif.

---

## Slide 2 — Problématique métier & publics cibles *(0:30 – 1:30)*
**Question centrale** :  
*Comment les contextes géopolitiques, l'avantage du terrain et les évolutions tactiques ont-ils transformé le football international depuis 1872 ?*

- **Public principal — Médias & journalistes sportifs** : tendances historiques avant-match, domination des nations, performance aux tirs au but.
- **Public secondaire — Confédérations & fédérations** : équilibre matchs amicaux vs officiels, évolution offensive/défensive, dynamique des fins de match.
- **Réponse apportée** : **8 KPIs analytiques** adossés à un schéma en étoile Kimball et un dashboard interactif filtrable.

---

## Slide 3 — Sources de données & volume *(1:30 – 2:30)*
*Source principale : dataset Kaggle « International football results from 1872 to 2017 » (Mart Jürisoo, mis à jour jusqu'en octobre 2026)*

| Fichier | Lignes | Couverture | Rôle dans le pipeline |
| :--- | :---: | :--- | :--- |
| `results.csv` | **49 945** | `1872-11-30` → `2026-10-06` | Base des faits (scores, tournois, lieux) |
| `goalscorers.csv` | **47 914** | `1916-07-02` → `2026-07-19` | Minutes des buts (KPI 06, **15 540** matchs) |
| `shootouts.csv` | **700** | `1967-08-22` → `2026-10-05` | Séances de tirs au but (KPI 05) |
| `former_names.csv` | **36** | Historique | Normalisation des anciens noms de pays hôtes |
| `team_confederations.csv` | **337** | Référentiel | Enrichissement `confederation` / `continent` (branche Partie 1) |

- **Vigilance** : `goalscorers.csv` couvre **31,1 %** des matchs ; `254` minutes valent `'NA'`.

---

## Slide 4 — Architecture ELT : `RAW → STAGING → INTERMEDIATE → MARTS` *(2:30 – 3:45)*
```text
CSV Kaggle ──▶ RAW (DuckDB) ──▶ STAGING (4 vues) ──▶ INTERMEDIATE (7 tables) ──▶ MARTS (Schéma en étoile)
```

- **STAGING (vues)** : typage strict, `TRIM`, conversion `'NA'` → `NULL` (`TRY_CAST`), zéro suppression.
- **INTERMEDIATE (tables)** : gestion du doublon du `1974-02-17` (*Tahiti vs New Caledonia*), appariement des `700` tirs au but (`699` appariés, `1` écart tracé), agrégation des buts au grain match, classification des `225` tournois.
- **MARTS (schéma en étoile Kimball)** :
  - **`fct_matches`** : **49 945** lignes (1 ligne = 1 match)
  - **`dim_date`** : **16 535** dates (`year`, `decade`, `era`)
  - **`dim_team`** : **337** équipes (*role-playing* : domicile, extérieur, vainqueur TAB)
  - **`dim_tournament`** : **225** tournois (`Amical`, `Régional`, `Mondial`)
  - **`dim_location`** : **3 166** lieux (pays hôte normalisé)

---

## Slide 5 — Industrialisation & Qualité (`dbt build`) *(3:45 – 5:00)*
- **Validation automatisée** : `dbt build` exécute **160 objets/contrôles** (`5` seeds, `16` modèles, **`139` tests** — `PASS=160, WARN=0, ERROR=0`).
- **Tests clés** : unicité des PK, intégrité référentielle FK (`relationships`), valeurs autorisées (`accepted_values`), et test métier SQL `assert_fct_matches_score_and_outcome_consistent`.
- **Défis résolus** :
  1. Doublon naturel `1974-02-17` conservé grâce à `match_occurrence_num` dans le MD5 de `match_id`.
  2. Absence de `DISTINCT` aveugle sur `goalscorers` (`45` groupes de lignes identiques, `79` lignes excédentaires, `124` lignes concernées, dont `10` groupes avec buteur et minute connus).
  3. Traçabilité des `37` tirs au but sur matchs non nuls et de l'unique séance non appariée (`2011-06-29 Saare County vs Åland Islands`).

---

## Slide 6 — Vue d'ensemble des 8 KPIs (`analyses/`) *(5:00 – 5:45)*
*8 requêtes SQL documentées, compilées via `dbt compile` et vérifiées sur `dev.duckdb`.*

| KPI | Indicateur | Valeur globale validée |
| :--- | :--- | :---: |
| **01** | Avantage du domicile (hors neutre) | **50,73 %** (`18 603 / 36 669`) |
| **02** | Moyenne de buts par match | **2,94** (`146 777 / 49 945`) |
| **03** | Part des matchs amicaux | **36,57 %** (`18 263 / 49 945`) |
| **04** | Ratio de victoires par équipe (global) | **0,3865** (`38 604 / 99 890`) |
| **05** | Réussite aux tirs au but | **50,00 %** (`699` séances ; `53,51 %` domicile) |
| **06** | Buts tardifs (`+75'`) | **22,04 %** (`10 505 / 47 660`) |
| **07** | Pourcentage de matchs nuls | **22,71 %** (`11 341 / 49 945`) |
| **08** | Différence moyenne de buts (dom – ext) | **+0,573** (`+0,673` hors neutre) |

---

## Slide 7 — Évolution du jeu : buts & matchs nuls (KPI 02 & KPI 07) *(5:45 – 7:00)*
- **Baisse historique du nombre de buts** : de **5,58** buts/match (1880) et **4,34** (1940) à un creux de **2,53** dans les années **1980**, puis stabilisation à **2,73–2,80** (1990–2020).
- **Effet miroir sur les matchs nuls** : montée jusqu'au pic tactique des années **1980** (**26,22 %** hors terrain neutre), avant un retour à **22,23 %** dans les années 2020.
- **Écart par type de compétition** :
  - **Amical** : **25,08 %** de nuls (`2,88` buts/match)
  - **Régional** : **21,49 %** de nuls (`3,00` buts/match)
  - **Mondial** : **21,03 %** de nuls (`2,93` buts/match)
- *Visuel conseillé* : Double courbe par décennie (KPI 02 en buts + KPI 07 en `%`) mettant en évidence le point d'inflexion des années 1980.

---

## Slide 8 — L'avantage du terrain face à la neutralisation (KPI 01 & KPI 08) *(7:00 – 8:00)*
- **Stabilité remarquable du taux de victoire à domicile (KPI 01)** : **50,73 %** sur l'ensemble des matchs non neutres, oscillement très faible depuis 1960 (**49,05 %** en 1980 → **50,88 %** en 2020).
- **Insight clé (effet de structure — KPI 08)** :
  - L'écart global apparent baisse de **+0,866** (1940) à **+0,484** (2020).
  - Mais la part des matchs sur **terrain neutre** a bondi de **12,52 %** (1920) à **33,34 %** (2020) !
  - **Hors terrain neutre**, l'avantage reste élevé : **+0,660** but/match en 2020 (vs **+0,133** sur terrain neutre).
- *Leçon BI* : toujours segmenter un indicateur agrégé par un facteur de confusion (`is_neutral`).

---

## Slide 9 — Structuration du calendrier & fins de match (KPI 03 & KPI 06) *(8:00 – 9:00)*
- **Recul massif des amicaux (KPI 03)** :
  - De **63,30 %** (1920) et **54,13 %** (1950) à seulement **25,11 %** dans les années 2020 (**74,89 %** de matchs officiels !).
  - Facteur : essor des qualifications mondiales/continentales et création de compétitions régulières (ex. *UEFA Nations League*, `762` matchs).
- **Montée des buts tardifs `+75'` (KPI 06)** :
  - Progression continue de **16,00 %** (1920) et **18,09 %** (1950) à **23,97 %** (2010) et **23,61 %** (2020).
  - **Transparence data** : couverture `goalscorers.csv` passée de **5,45 %** (1910) à **42,91 %** (2020) — ne jamais présenter KPI 06 comme exhaustif !

---

## Slide 10 — Domination des sélections & tirs au but (KPI 04 & KPI 05) *(9:00 – 10:00)*
- **KPI 04 — Ratio de victoires (`>= 500` matchs)** :
  - **Brésil** (`0,6345`, 677/1 067) · **Espagne** (`0,5937`, 472/795) · **Allemagne** (`0,5794`, 602/1 039) · **Angleterre** (`0,5753`, 634/1 102) · **Iran** (`0,5707`, 355/622)
  - Repères : **France** (`0,5132`, 486/947) · **Maroc** (`0,4976`, 311/625)
- **KPI 05 — Tirs au but (`>= 10` séances)** :
  - **Indonésie** (`84,62 %`, 11/13) · **Arabie saoudite** (`81,82 %`, 9/11) · **Guinée** (`80,00 %`, 8/10) · **Argentine** (`65,22 %`, 15/23) · **Croatie** (`63,64 %`, 7/11)
  - Contre-performance notable : **Pays-Bas** (`18,18 %`, 2/11)
- **Piège BI mis en évidence** : sans seuil/filtre FIFA, **Jersey** (`0,6511`) et **Padania** (`100 %`, 6/6) remontent en tête ! D'où l'importance de la future dimension `confederation`.

---

## Slide 11 — Tableau de bord Metabase & démonstration live *(10:00 – 12:30)*
- **Connexion** : base `dev.duckdb` montée en **lecture seule** (`read_only`) via `duckdb.metabase-driver.jar` (pas de blocage lors de `dbt build`).
- **Parcours narratif** :
  1. *Vue exécutive* (cartes KPI globales + KPI 03 amicaux vs officiels)
  2. *Dynamique du jeu* (KPI 02 buts/match, KPI 07 matchs nuls, KPI 06 buts tardifs)
  3. *Avantage du terrain* (KPI 01 victoire domicile, KPI 08 écart de buts)
  4. *Performance des nations* (KPI 04 classement victoires, KPI 05 tirs au but)
- **Filtres globaux actifs** : `annee`, `decennie`, `equipe`, `tournoi`, `pays`.
- **Filtres préparés** *(à activer après fusion Partie 1)* : `confederation`, `continent`.
- **Démo live** : filtrer sur une équipe (ex. `Morocco` ou `Brazil`) puis sur la décennie `2020`.

---

## Slide 12 — Limites des données & gouvernance *(12:30 – 13:45)*
1. **Couverture partielle des buteurs** : `goalscorers.csv` couvre `15 540 / 49 945` matchs (`31,1 %`) et compte `254` minutes `'NA'`.
2. **Sélections non-FIFA / historiques** : présentes dans `dim_team` (`337` entités) — requiert `confederation` / `continent` (travail en cours sur `feat/enrichment-quality-tests`, sans aucune invention de correspondances).
3. **Classification des tournois** : règle SQL stricte (`Friendly` = non officiel) ; `5` tournois portant *Friendship* (`106` matchs : *African Friendship Games* `55`, *UAE Friendship Tournament* `31`, *Beijing International Friendship Tournament* `10`, *International Friendship Championship* `6`, *Guangzhou International Friendship Tournament* `4`) restent classés `Régional`.
4. **Anomalies sources tracées** : `1` séance de tirs au but non appariée (`2011-06-29`) et `37` sur matchs non nuls.

---

## Slide 13 — Conclusion & perspectives *(13:45 – 15:00)*
**Ce que le projet démontre** :
- Un pipeline **ELT propre, testé et reproductible** (`160/160` validations `dbt build`).
- **3 enseignements majeurs** issus des données réelles :
  1. Le football s'est **professionnalisé et intensifié** (part des amicaux divisée par 2,5 : `63 % → 25 %` ; buts tardifs `+75'` en hausse : `16 % → 24 %`).
  2. L'avantage du domicile reste **structurellement stable** (`50,73 %`, `+0,66` but hors terrain neutre en 2020).
  3. Les années **1980** marquent le creux offensif historique (`2,53` buts/match, pic de nuls à `26,22 %` hors neutre).

**Perspectives** :
- Fusionner la branche Partie 1 (`feat/enrichment-quality-tests`) pour activer les filtres `confederation` et `continent` (déjà préparés dans `analyses/` et Metabase).
- Ajouter une table de faits `fct_goals` (grain = 1 but) pour analyser penalties, csc et meilleurs buteurs.
- Intégrer le classement FIFA historique et automatiser le rafraîchissement via CI.

**Merci pour votre attention — place aux questions !**
