
-- ANALYSIS 1: TOP RATED MOVIES


WITH ratings_summary AS (
    SELECT
        movie_id,
        ROUND(AVG(rating),2) AS average_rating,
        COUNT(*) AS total_ratings
    FROM {{ ref('fact_ratings') }}
    GROUP BY movie_id
    HAVING COUNT(*) >= 100
)

SELECT
    m.movie_title,
    rs.average_rating,
    rs.total_ratings
FROM ratings_summary rs
JOIN {{ ref('dim_movies') }} m
    ON rs.movie_id = m.movie_id
ORDER BY average_rating DESC
LIMIT 20;



-- ANALYSIS 2: GENRE PERFORMANCE


SELECT
    genre,
    ROUND(AVG(rating),2) AS average_rating,
    COUNT(DISTINCT movie_id) AS total_movies,
    COUNT(*) AS total_ratings
FROM {{ ref('ep_movie_with_tags') }}
GROUP BY genre
ORDER BY average_rating DESC;


-- ANALYSIS 3: USER ENGAGEMENT


SELECT
    user_id,
    COUNT(*) AS ratings_given,
    ROUND(AVG(rating),2) AS average_rating_given,
    MIN(rating_timestamp) AS first_activity,
    MAX(rating_timestamp) AS latest_activity
FROM {{ ref('fact_ratings') }}
GROUP BY user_id
ORDER BY ratings_given DESC
LIMIT 20;


-- ANALYSIS 4: USER SEGMENTATION


WITH user_activity AS (
    SELECT
        user_id,
        COUNT(*) AS ratings_given
    FROM {{ ref('fact_ratings') }}
    GROUP BY user_id
)

SELECT
    CASE
        WHEN ratings_given >= 500 THEN 'Power User'
        WHEN ratings_given >= 100 THEN 'Active User'
        ELSE 'Casual User'
    END AS user_segment,
    COUNT(*) AS total_users
FROM user_activity
GROUP BY user_segment
ORDER BY total_users DESC;



-- ANALYSIS 5: MOST TAGGED MOVIES


SELECT
    m.movie_title,
    COUNT(*) AS total_tags
FROM {{ ref('fact_genome_scores') }} gs
JOIN {{ ref('dim_movies') }} m
    ON gs.movie_id = m.movie_id
GROUP BY m.movie_title
ORDER BY total_tags DESC
LIMIT 20;



-- ANALYSIS 6: TOP GENOME TAGS


SELECT
    gt.tag_name,
    ROUND(AVG(gs.relevance_score),3) AS avg_relevance,
    COUNT(*) AS occurrences
FROM {{ ref('fact_genome_scores') }} gs
JOIN {{ ref('dim_genome_tags') }} gt
    ON gs.tag_id = gt.tag_id
GROUP BY gt.tag_name
ORDER BY avg_relevance DESC
LIMIT 20;


-- ANALYSIS 7: MOVIE RELEASE TREND


SELECT
    release_year,
    COUNT(*) AS movies_released
FROM {{ ref('mart_movie_releases') }}
GROUP BY release_year
ORDER BY release_year;


-- ANALYSIS 8: MOVIES WITH HIGHEST USER ENGAGEMENT


SELECT
    m.movie_title,
    COUNT(DISTINCT r.user_id) AS unique_users,
    COUNT(*) AS total_ratings
FROM {{ ref('fact_ratings') }} r
JOIN {{ ref('dim_movies') }} m
    ON r.movie_id = m.movie_id
GROUP BY m.movie_title
ORDER BY unique_users DESC
LIMIT 20;



-- ANALYSIS 9: RATING DISTRIBUTION


SELECT
    rating,
    COUNT(*) AS frequency
FROM {{ ref('fact_ratings') }}
GROUP BY rating
ORDER BY rating;



-- ANALYSIS 10: MOST POPULAR GENRES


SELECT
    genre,
    COUNT(*) AS total_ratings
FROM {{ ref('ep_movie_with_tags') }}
GROUP BY genre
ORDER BY total_ratings DESC;



-- ANALYSIS 11: TOP 10 MOVIES BY RANK


WITH movie_rankings AS (
    SELECT
        m.movie_title,
        ROUND(AVG(r.rating),2) AS avg_rating,
        COUNT(*) AS total_ratings,
        DENSE_RANK() OVER(
            ORDER BY AVG(r.rating) DESC
        ) AS movie_rank
    FROM {{ ref('fact_ratings') }} r
    JOIN {{ ref('dim_movies') }} m
        ON r.movie_id = m.movie_id
    GROUP BY m.movie_title
    HAVING COUNT(*) >= 100
)

SELECT *
FROM movie_rankings
WHERE movie_rank <= 10
ORDER BY movie_rank;


-- ANALYSIS 12: MOVIE PERFORMANCE DASHBOARD


SELECT
    m.movie_title,
    m.genres,
    COUNT(DISTINCT r.user_id) AS unique_users,
    COUNT(r.rating) AS total_ratings,
    ROUND(AVG(r.rating),2) AS avg_rating,
    ROUND(AVG(gs.relevance_score),3) AS avg_tag_relevance
FROM {{ ref('fact_ratings') }} r
JOIN {{ ref('dim_movies') }} m
    ON r.movie_id = m.movie_id
LEFT JOIN {{ ref('fact_genome_scores') }} gs
    ON r.movie_id = gs.movie_id
GROUP BY
    m.movie_title,
    m.genres
HAVING COUNT(r.rating) >= 50
ORDER BY avg_rating DESC;