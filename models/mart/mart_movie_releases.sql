{{ config (materialized='table') }}

WITH fact_rating AS (
    SELECT * FROM
        {{ ref('fact_ratings') }}        
),
seed_date AS (
    SELECT * FROM {{ ref('seeds_movie_relese_datasets') }}
)

SELECT 
    fr.*,
    CASE
        WHEN sd.release_date IS NULL THEN 'Unknown'
        WHEN sd.release_date < CURRENT_DATE THEN 'Released'
        ELSE 'Upcoming'
    END AS release_status
FROM fact_ratings fr
LEFT JOIN seed_date sd
    ON fr.movie_id = sd.movie_id