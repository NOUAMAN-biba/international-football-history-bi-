-- Vérifie la qualité et la cohérence des données enrichies dans team_confederations :
-- 1. Aucun enrichissement partiel (les 4 colonnes confederation, continent, source_ref, license sont toutes renseignées ou toutes NULL).
-- 2. Traçabilité vérifiable (URL https://, identifiant Wikidata Q-ID, licence ouverte CC0 ou Public Domain).
-- 3. Cohérence métier entre confédération sportive et continent géographique (incluant les exceptions transcontinentales documentées).
-- 4. Préservation des 9 sélections historiques dissoutes à NULL (aucune correspondance moderne inventée).
WITH tc_norm AS (
    SELECT
        TRIM(official_team_name) AS official_team_name,
        NULLIF(TRIM(confederation), '') AS confederation,
        NULLIF(TRIM(continent), '') AS continent,
        NULLIF(TRIM(source_ref), '') AS source_ref,
        NULLIF(TRIM(license), '') AS license
    FROM {{ ref('team_confederations') }}
)

SELECT
    official_team_name,
    confederation,
    continent,
    source_ref,
    license
FROM tc_norm
WHERE (
        (confederation IS NOT NULL OR continent IS NOT NULL OR source_ref IS NOT NULL OR license IS NOT NULL)
        AND (confederation IS NULL OR continent IS NULL OR source_ref IS NULL OR license IS NULL)
    )
   OR (
        confederation IS NOT NULL
        AND (
            source_ref NOT LIKE '%https://%'
            OR NOT REGEXP_MATCHES(source_ref, 'Wikidata \(Q[0-9]+\)')
            OR (license NOT LIKE '%CC0%' AND license NOT LIKE '%Public Domain%')
        )
    )
   OR (
        confederation IS NOT NULL
        AND NOT (
            (confederation = 'CAF' AND continent = 'Africa')
            OR (confederation = 'CONMEBOL' AND continent = 'South America')
            OR (confederation = 'OFC' AND continent = 'Oceania')
            OR (confederation = 'AFC' AND continent IN ('Asia', 'Oceania'))
            OR (confederation = 'UEFA' AND continent IN ('Europe', 'Asia'))
            OR (confederation = 'CONCACAF' AND continent IN ('North America', 'South America'))
            OR (confederation = 'Non-FIFA' AND continent IN ('Africa', 'Asia', 'Europe', 'North America', 'Oceania', 'South America'))
        )
    )
   OR (
        official_team_name IN (
            'Czechoslovakia', 'German DR', 'Manchukuo', 'North Vietnam',
            'Saarland', 'South Yemen', 'Vietnam Republic', 'Yemen DPR', 'Yugoslavia'
        )
        AND (confederation IS NOT NULL OR continent IS NOT NULL)
    )
