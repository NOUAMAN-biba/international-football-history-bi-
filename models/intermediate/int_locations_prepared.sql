WITH distinct_locations AS (
    SELECT DISTINCT
        city,
        country,
        is_neutral
    FROM {{ ref('stg_results') }}
)

SELECT
    MD5(CONCAT_WS('|', l.city, l.country, CAST(l.is_neutral AS VARCHAR))) AS location_id,
    l.city,
    l.country AS raw_country,
    COALESCE(fn.current_team_name, l.country) AS normalized_country,
    (fn.former_team_name IS NOT NULL) AS is_former_country_name,
    l.is_neutral
FROM distinct_locations AS l
LEFT JOIN {{ ref('stg_former_names') }} AS fn
    ON l.country = fn.former_team_name
