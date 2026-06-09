WITH raw_ratings AS (
    SELECT *
    FROM NETFLIX.RAW.RAW_RATINGS
)

SELECT
    userid AS user_id,
    movieid AS movie_id,
    rating AS rating,
    TO_TIMESTAMP_LTZ(timestamp) AS rating_timestamp
FROM raw_ratings