SELECT
    location_id,
    city,
    normalized_country AS country,
    is_neutral
FROM {{ ref('int_locations_prepared') }}
