WITH raw_movies AS (
    -- SELECT * FROM {{ source('netflix', 'r_movies') }} if we not create sources.yml file then we can directly use the table name in the database
    SELECT * FROM  {{ source('netflix', 'r_movies') }}   
)

SELECT
    movieid AS movie_id,
    title,
    genres
FROM raw_movies