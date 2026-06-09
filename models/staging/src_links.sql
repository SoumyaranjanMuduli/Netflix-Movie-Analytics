WITH raw_links AS (
    SELECT *
    FROM NETFLIX.RAW.RAW_LINKS
)

SELECT
    movieid AS movie_id,
    imdbid AS imdb_id,
    tmdbid AS tmdb_id
FROM raw_links