-- Mart layer: one row per segment for report summary.
CREATE OR REPLACE TABLE `{{ project_id }}.{{ mart_dataset }}.country_segment_summary`
CLUSTER BY country_segment
AS
SELECT
  country_segment,
  COUNT(*) AS country_count,
  SUM(users) AS total_users,
  SUM(sessions) AS total_sessions,
  SUM(purchases) AS total_purchases,
  SUM(revenue) AS total_revenue,
  SAFE_DIVIDE(SUM(purchasers), SUM(users)) AS weighted_conversion_rate,
  SAFE_DIVIDE(SUM(revenue), SUM(purchases)) AS weighted_aov,
  SAFE_DIVIDE(SUM(revenue), SUM(users)) AS weighted_revenue_per_user,
  AVG(engagement_per_user) AS avg_engagement_per_user,
  AVG(hesitation_score) AS avg_hesitation_score,
  ARRAY_AGG(STRUCT(country, users, revenue, conversion_rate, aov, recommended_action) ORDER BY revenue DESC LIMIT 5) AS top_countries
FROM `{{ project_id }}.{{ mart_dataset }}.country_segments`
GROUP BY country_segment;
