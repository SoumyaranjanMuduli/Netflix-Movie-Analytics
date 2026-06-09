# 🎬 Netflix Movie Analytics — dbt + Snowflake Data Pipeline

> A production-style analytics engineering project built with **dbt (data build tool)** and **Snowflake**, transforming raw MovieLens dataset (loaded via AWS S3) into a fully modeled, tested, and documented analytics layer — covering movie performance, user engagement, genre trends, and content tagging intelligence.

---

## 📌 Project Overview

This project takes raw Netflix/MovieLens data loaded into Snowflake's `RAW` schema and builds a clean, structured analytics pipeline using dbt's layered modeling approach — staging → dim/fact → mart. The result is a set of query-ready tables that answer real business questions about movie ratings, user behavior, genre performance, and content relevance scoring.

**Stack:** dbt Core · Snowflake · AWS S3 (raw data source) · SQL · dbt_utils  
**Project name:** `netflix`  
**Snowflake schema structure:** `RAW` → `DEV` (staging/dim/fact/mart)

---

## 🗂️ Data Sources

Raw data is loaded from **AWS S3 into Snowflake's `RAW` schema** as 7 source tables:

| Source Table | Description |
|---|---|
| `raw_movies` | Movie IDs, titles, and genre strings |
| `raw_ratings` | User ratings with timestamps (userId, movieId, rating, timestamp) |
| `raw_tags` | User-applied free-text tags per movie |
| `raw_links` | IMDb and TMDb cross-reference IDs |
| `raw_genome_scores` | ML-generated relevance scores for each movie-tag pair (0 to 1) |
| `raw_genome_tags` | Tag ID to tag name mapping (1,128 unique tags) |
| `raw_genres` | Genre reference data |

---

## 🏗️ Data Model Architecture

The project follows a **3-layer dbt modeling structure**:

```
AWS S3 (raw CSVs)
      │
      ▼
Snowflake RAW schema (7 source tables)
      │
      ▼
┌─────────────────────────────────────────────┐
│  STAGING LAYER  (views)                     │
│  src_movie · src_ratings · src_tags         │
│  src_links · src_genome_tag · sec_genome_scores │
└──────────────────┬──────────────────────────┘
                   │
                   ▼
┌─────────────────────────────────────────────┐
│  DIMENSION & FACT LAYER  (tables)           │
│                                             │
│  dim_movies          fact_ratings           │
│  dim_users           fact_genome_scores     │
│  dim_genome_tags     ep_movie_with_tags     │
│  dim_movies_with_tags (ephemeral)           │
└──────────────────┬──────────────────────────┘
                   │
                   ▼
┌─────────────────────────────────────────────┐
│  MART LAYER  (table)                        │
│  mart_movie_releases                        │
│  (ratings joined with seed release dates)  │
└─────────────────────────────────────────────┘
                   │
                   ▼
┌─────────────────────────────────────────────┐
│  ANALYTICS  (12 analysis queries)           │
│  Top rated movies · Genre performance       │
│  User segmentation · Engagement ranking     │
└─────────────────────────────────────────────┘
```

---

## 📁 Project Structure

```
NFX/
│
├── models/
│   ├── sources.yml                    # 7 Snowflake raw source table definitions
│   ├── schema.yml                     # Column-level tests and model descriptions
│   │
│   ├── staging/
│   │   ├── src_movie.sql              # Rename + clean raw_movies
│   │   ├── src_ratings.sql            # Cast timestamp → TIMESTAMP_LTZ
│   │   ├── src_tags.sql               # Cast tag timestamps, materialized as table
│   │   ├── src_genome_tag.sql         # Clean genome tag IDs
│   │   ├── src_links.sql              # IMDb / TMDb cross-reference
│   │   └── sec_genome_scores.sql      # Filter and expose genome relevance scores
│   │
│   ├── dim/
│   │   ├── dim_movies.sql             # INITCAP title, SPLIT genres → genre_array
│   │   ├── dim_users.sql              # UNION DISTINCT users from ratings + tags
│   │   ├── dim_genome_tags.sql        # Clean tag names (INITCAP + TRIM)
│   │   └── dim_movies_with_tags.sql   # Ephemeral: movies × scores × tags joined
│   │
│   ├── fact/
│   │   ├── fact_ratings.sql           # Incremental model — new ratings only
│   │   ├── fact_genome_scores.sql     # ROUND(relevance, 4), filter relevance > 0
│   │   └── ep_movie_with_tags.sql     # Expose ephemeral movie-tag model as fact
│   │
│   └── mart/
│       └── mart_movie_releases.sql    # Ratings + seed release dates + release_status
│
├── analyses/
│   └── movie_analysis.sql             # 12 analytical SQL queries (see below)
│
├── snapshots/
│   └── snap_tags.sql                  # SCD Type 2 snapshot on user tags (timestamp strategy)
│
├── macros/
│   └── no_nulls_in_col.sql            # Custom macro: checks all columns for NULLs
│
├── tests/
│   └── relevance_score_test.sql       # Custom test: no NULL rows in fact_genome_scores
│
├── seeds/
│   └── seeds_movie_relese_datasets.csv # Static movie release dates (movie_id, release_date)
│
├── packages.yml                        # dbt_utils dependency
└── dbt_project.yml                     # Project config: staging=view, dim/fact=table
```

---

## 🔧 Model Details

### Staging Layer
All staging models read from Snowflake `RAW` schema sources and apply lightweight cleaning — renaming columns to snake_case, casting timestamps, and filtering junk rows. No business logic here.

| Model | Key Transformation |
|---|---|
| `src_movie` | `movieid → movie_id`, exposes title and genres |
| `src_ratings` | `TO_TIMESTAMP_LTZ(timestamp)` for proper timezone handling |
| `src_tags` | Materialized as **table** (heavy join downstream); cast tag timestamp |
| `src_genome_tag` | Exposes `tag_id` and raw `tag` text |
| `sec_genome_scores` | Filters and exposes `movie_id`, `tag_id`, `relevance` |
| `src_links` | Cross-reference `imdb_id`, `tmdb_id` per movie |

### Dimension Layer
| Model | Materialization | Key Logic |
|---|---|---|
| `dim_movies` | table | `INITCAP(TRIM(title))` for clean titles; `SPLIT(genres, '\|')` → `genre_array` |
| `dim_users` | table | `UNION` of distinct users from ratings and tags — covers all active users |
| `dim_genome_tags` | table | `INITCAP(TRIM(tag))` for normalized tag names |
| `dim_movies_with_tags` | **ephemeral** | 3-way join: movies × genome_scores × genome_tags — reused in downstream fact |

### Fact Layer
| Model | Materialization | Key Logic |
|---|---|---|
| `fact_ratings` | **incremental** | Only processes new rows where `rating_timestamp > MAX(existing)`. Schema change = fail. |
| `fact_genome_scores` | table | `ROUND(relevance, 4)`, filters `relevance > 0` |
| `ep_movie_with_tags` | table | Exposes the ephemeral `dim_movies_with_tags` as a queryable fact table |

### Mart Layer
| Model | Materialization | Key Logic |
|---|---|---|
| `mart_movie_releases` | table | Joins `fact_ratings` with seed `release_date` data; derives `release_status`: Released / Upcoming / Unknown |

---

## 📊 Analytics Queries (12 Business Questions)

The `analyses/movie_analysis.sql` file contains 12 production-ready analytical queries:

| # | Query | Answers |
|---|---|---|
| 1 | Top Rated Movies | Movies with avg rating ≥ threshold and 100+ ratings, ranked |
| 2 | Genre Performance | Avg rating, total movies, total ratings per genre |
| 3 | User Engagement | Ratings count, avg rating, first and last activity per user |
| 4 | User Segmentation | Power User (500+) / Active User (100+) / Casual User breakdown |
| 5 | Most Tagged Movies | Movies with highest total genome tag associations |
| 6 | Top Genome Tags | Tags with highest avg relevance score across all movies |
| 7 | Movie Release Trend | Count of movies released per year |
| 8 | Highest Engagement Movies | Unique users + total ratings per movie |
| 9 | Rating Distribution | Frequency count per rating value (1–5) |
| 10 | Most Popular Genres | Total ratings per genre |
| 11 | Top 10 by Rank | `DENSE_RANK()` on avg rating with 100+ ratings filter |
| 12 | Movie Performance Dashboard | Unified view: users, ratings, avg rating, avg tag relevance per movie |

---

## 🧪 Testing & Data Quality

### Schema Tests (`schema.yml`)
dbt built-in tests applied at column level:

| Model | Column | Tests |
|---|---|---|
| `dim_movies` | `movie_id`, `movie_title` | `not_null` |
| `dim_users` | `user_id` | `unique`, `not_null` |
| `dim_genome_tags` | `tag_id`, `tag_name` | `unique` / `not_null` |
| `fact_ratings` | `user_id`, `movie_id`, `rating` | `not_null` |
| `fact_ratings` | `movie_id` | `relationships` → `dim_movies.movie_id` |
| `fact_genome_scores` | `movie_id`, `tag_id`, `relevance_score` | `not_null` |

### Custom Macro — `no_nulls_in_col`
```sql
{% macro no_nulls_in_col(model) %}
  SELECT * FROM {{ model }} WHERE
  {% for col in adapter.get_columns_in_relation(model) %}
      {{ col.name }} IS NULL OR
  {% endfor %}
  FALSE
{% endmacro %}
```
Dynamically checks **every column** in any model for NULL values — no hardcoding column names needed.

### Custom Test — `relevance_score_test.sql`
Uses the `no_nulls_in_col` macro directly on `fact_genome_scores` to validate no NULL rows exist after relevance filtering.

---

## 📸 Snapshot — SCD Type 2 on Tags

`snapshots/snap_tags.sql` tracks **historical changes in user-applied tags** using dbt's snapshot feature:

- **Strategy:** `timestamp` (tracks changes via `tag_timestamp`)
- **Unique key:** composite `[movie_id, user_id, tag]`
- **Surrogate key:** generated using `dbt_utils.generate_surrogate_key()`
- **Hard deletes:** invalidated (`invalidate_hard_deletes=True`)

This means if a user changes or removes a tag, the old record is preserved with a `dbt_scd_invalidated_at` timestamp — full audit trail.

---

## 🌱 Seeds

`seeds/seeds_movie_relese_datasets.csv` — a static reference table loaded directly into Snowflake via `dbt seed`. Contains `movie_id` and `release_date` for the first 10 movies, joined in `mart_movie_releases` to derive `release_status`.

---

## 🚀 How to Run

```bash
# Install dbt with Snowflake adapter
pip install dbt-snowflake

# Install project dependencies (dbt_utils)
dbt deps

# Load seed data
dbt seed

# Run all models
dbt run

# Run tests
dbt test

# Run specific layer only
dbt run --select staging
dbt run --select dim
dbt run --select fact
dbt run --select mart

# Generate and serve documentation
dbt docs generate
dbt docs serve
```

---

## ⚙️ Snowflake Connection Profile (`profiles.yml`)

```yaml
netflix:
  target: dev
  outputs:
    dev:
      type: snowflake
      account: <your_account>
      user: <your_user>
      password: <your_password>
      role: <your_role>
      database: NETFLIX
      warehouse: <your_warehouse>
      schema: DEV
      threads: 4
```

---

## 📦 Dependencies

```yaml
# packages.yml
packages:
  - package: dbt-labs/dbt_utils
    version: [">=1.0.0"]
```

Run `dbt deps` to install.

---

## 🔑 Key Engineering Decisions

| Decision | Reason |
|---|---|
| `fact_ratings` as **incremental** | Ratings dataset is large and append-only — full refresh would be wasteful |
| `dim_movies_with_tags` as **ephemeral** | Used only as an intermediate join result, not needed as a standalone table |
| `src_tags` materialized as **table** | Referenced in multiple downstream models — view re-execution would be costly |
| `on_schema_change = 'fail'` in fact_ratings | Prevents silent schema drift from breaking incremental loads |
| `SPLIT(genres, '\|')` in dim_movies | Enables array-level genre filtering and unnesting in downstream queries |
| Surrogate key in snapshots | Ensures uniqueness on composite natural key `[movie_id, user_id, tag]` |

---

## 👤 Author

**Soumya Ranjan Muduli**  
[LinkedIn](https://linkedin.com/in/soumyaranjan2003) · [GitHub](https://github.com/SoumyaranjanMuduli) · [Portfolio](https://soumya-ranjan-nu.vercel.app)
