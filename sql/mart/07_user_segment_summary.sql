-- Mart layer: summary table for dashboard/reporting.
CREATE OR REPLACE TABLE `{{ project_id }}.{{ mart_dataset }}.user_segment_summary`
CLUSTER BY country_segment, user_segment
AS
SELECT
  country_segment,
  country,
  user_segment,
  potential_grade,
  COUNT(*) AS users,
  SUM(purchase_events) AS purchase_events,
  SUM(transactions) AS transactions,
  ROUND(SUM(revenue), 2) AS revenue,
  ROUND(AVG(weighted_user_potential_score), 2) AS avg_weighted_user_potential_score,
  ROUND(AVG(engagement_pct_in_country), 4) AS avg_engagement_pct_in_country,
  ROUND(AVG(intent_pct_in_country), 4) AS avg_intent_pct_in_country,
  ROUND(AVG(value_pct_in_country), 4) AS avg_value_pct_in_country,
  ROUND(AVG(hesitation_pct_in_country), 4) AS avg_hesitation_pct_in_country
FROM `{{ project_id }}.{{ mart_dataset }}.user_segments`
GROUP BY country_segment, country, user_segment, potential_grade;
