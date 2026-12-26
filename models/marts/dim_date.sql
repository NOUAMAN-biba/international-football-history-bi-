WITH distinct_dates AS (
    SELECT DISTINCT
        date_id,
        match_date
    FROM {{ ref('int_matches_enriched') }}
)

SELECT
    date_id,
    match_date AS full_date,
    CAST(EXTRACT(DAY FROM match_date) AS INTEGER) AS day,
    CAST(EXTRACT(MONTH FROM match_date) AS INTEGER) AS month,
    STRFTIME(match_date, '%B') AS month_name,
    CAST(EXTRACT(YEAR FROM match_date) AS INTEGER) AS year,
    CAST(FLOOR(EXTRACT(YEAR FROM match_date) / 10) * 10 AS INTEGER) AS decade,
    CASE
        WHEN EXTRACT(YEAR FROM match_date) < 1930 THEN '1872-1929 (Pionniers)'
        WHEN EXTRACT(YEAR FROM match_date) <= 1945 THEN '1930-1945 (Pré-1945)'
        WHEN EXTRACT(YEAR FROM match_date) <= 1969 THEN '1946-1969 (Après-guerre)'
        WHEN EXTRACT(YEAR FROM match_date) <= 1989 THEN '1970-1989 (Ère moderne)'
        WHEN EXTRACT(YEAR FROM match_date) <= 2009 THEN '1990-2009 (Mondialisation)'
        ELSE '2010-présent (Ère contemporaine)'
    END AS era
FROM distinct_dates
