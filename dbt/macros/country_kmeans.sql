-- Optional ML step. dbt has no native CREATE MODEL, so it runs as an operation after `dbt build`:
--   dbt run-operation country_kmeans
{% macro country_kmeans() %}
  {% set features = ref('country_features') %}
  {% do run_query(train_sql(features)) %}
  {% do run_query(predict_sql(features)) %}
  {{ log("country_segment_kmeans_model + country_segments_kmeans created", info=True) }}
{% endmacro %}

{% macro train_sql(features) %}
-- Optional ML layer: train a BigQuery ML K-means model using country-level features.
CREATE OR REPLACE MODEL `{{ features.database }}.{{ features.schema }}.country_segment_kmeans_model`
OPTIONS(
  model_type = 'kmeans',
  num_clusters = 5,
  standardize_features = TRUE,
  max_iterations = 50
) AS
SELECT
  IFNULL(conversion_rate, 0) AS conversion_rate,
  IFNULL(view_to_cart_rate, 0) AS view_to_cart_rate,
  IFNULL(cart_to_purchase_rate, 0) AS cart_to_purchase_rate,
  IFNULL(checkout_to_purchase_rate, 0) AS checkout_to_purchase_rate,
  IFNULL(aov, 0) AS aov,
  IFNULL(revenue_per_user, 0) AS revenue_per_user,
  IFNULL(engagement_per_user, 0) AS engagement_per_user,
  IFNULL(hesitation_score, 0) AS hesitation_score,
  IFNULL(cart_user_abandonment_rate, 0) AS cart_user_abandonment_rate,
  IFNULL(checkout_user_abandonment_rate, 0) AS checkout_user_abandonment_rate,
  IFNULL(item_diversity_purchase_ratio, 0) AS item_diversity_purchase_ratio
FROM {{ features }}
{% endmacro %}

{% macro predict_sql(features) %}
-- Optional ML layer: assign countries to learned clusters.
CREATE OR REPLACE TABLE `{{ features.database }}.{{ features.schema }}.country_segments_kmeans`
CLUSTER BY cluster_id, country
AS
WITH predicted AS (
  SELECT *
  FROM ML.PREDICT(
    MODEL `{{ features.database }}.{{ features.schema }}.country_segment_kmeans_model`,
    (
      SELECT
        country,
        IFNULL(conversion_rate, 0) AS conversion_rate,
        IFNULL(view_to_cart_rate, 0) AS view_to_cart_rate,
        IFNULL(cart_to_purchase_rate, 0) AS cart_to_purchase_rate,
        IFNULL(checkout_to_purchase_rate, 0) AS checkout_to_purchase_rate,
        IFNULL(aov, 0) AS aov,
        IFNULL(revenue_per_user, 0) AS revenue_per_user,
        IFNULL(engagement_per_user, 0) AS engagement_per_user,
        IFNULL(hesitation_score, 0) AS hesitation_score,
        IFNULL(cart_user_abandonment_rate, 0) AS cart_user_abandonment_rate,
        IFNULL(checkout_user_abandonment_rate, 0) AS checkout_user_abandonment_rate,
        IFNULL(item_diversity_purchase_ratio, 0) AS item_diversity_purchase_ratio
      FROM {{ features }}
    )
  )
)
SELECT
  country,
  CENTROID_ID AS cluster_id,
  NEAREST_CENTROIDS_DISTANCE AS nearest_centroids_distance,
  conversion_rate,
  view_to_cart_rate,
  cart_to_purchase_rate,
  checkout_to_purchase_rate,
  aov,
  revenue_per_user,
  engagement_per_user,
  hesitation_score,
  cart_user_abandonment_rate,
  checkout_user_abandonment_rate,
  item_diversity_purchase_ratio
FROM predicted
{% endmacro %}
