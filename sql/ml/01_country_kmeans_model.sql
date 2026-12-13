-- Optional ML layer: train a BigQuery ML K-means model using country-level features.
CREATE OR REPLACE MODEL `{{ project_id }}.{{ mart_dataset }}.country_segment_kmeans_model`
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
FROM `{{ project_id }}.{{ mart_dataset }}.country_features`;
