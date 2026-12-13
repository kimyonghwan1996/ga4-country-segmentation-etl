-- Optional ML layer: assign countries to learned clusters.
CREATE OR REPLACE TABLE `{{ project_id }}.{{ mart_dataset }}.country_segments_kmeans`
CLUSTER BY cluster_id, country
AS
WITH predicted AS (
  SELECT *
  FROM ML.PREDICT(
    MODEL `{{ project_id }}.{{ mart_dataset }}.country_segment_kmeans_model`,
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
      FROM `{{ project_id }}.{{ mart_dataset }}.country_features`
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
FROM predicted;
