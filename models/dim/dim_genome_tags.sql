WITH src_tag AS (
    SELECT *
    FROM {{ ref('src_genome_tag') }}
)

SELECT
    tag_id,
    INITCAP(TRIM(tag)) AS tag_name
FROM src_tag