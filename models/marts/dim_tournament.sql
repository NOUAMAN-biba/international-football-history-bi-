SELECT
    tournament_id,
    tournament_name,
    tournament_type,
    is_official
FROM {{ ref('int_tournaments_classified') }}
