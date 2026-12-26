WITH tournament_stats AS (
    SELECT
        tournament_name,
        COUNT(*) AS matches_count,
        MIN(match_date) AS first_match_date,
        MAX(match_date) AS last_match_date
    FROM {{ ref('stg_results') }}
    GROUP BY tournament_name
)

SELECT
    MD5(tournament_name) AS tournament_id,
    tournament_name,
    CASE
        WHEN tournament_name = 'Friendly' THEN 'Amical'
        WHEN tournament_name IN (
            'FIFA World Cup',
            'FIFA World Cup qualification',
            'Confederations Cup',
            'FIFA Series',
            'FIFA 75th Anniversary Cup',
            'CONMEBOL–UEFA Cup of Champions',
            'Intercontinental Cup',
            'Olympic Games',
            'Afro-Asian Games',
            'CONIFA World Football Cup',
            'CONIFA World Cup qualification',
            'CONIFA World Football Cup qualification',
            'Viva World Cup',
            'Mundialito',
            'World Unity Cup'
        ) THEN 'Mondial'
        ELSE 'Régional'
    END AS tournament_type,
    (tournament_name != 'Friendly') AS is_official,
    (tournament_name = 'Friendly') AS is_friendly,
    (tournament_name ILIKE '%qualification%') AS is_qualification,
    matches_count,
    first_match_date,
    last_match_date
FROM tournament_stats
