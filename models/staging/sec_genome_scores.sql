WITH raw_genome_scores AS (
    SELECT *
    FROM NETFLIX.RAW.RAW_GENOME_SCORES
)

SELECT
    movieid AS movie_id,
    tagid AS tag_id,
    relevance
FROM raw_genome_scores