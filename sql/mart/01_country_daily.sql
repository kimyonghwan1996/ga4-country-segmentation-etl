-- Mart layer: country-day metrics for trend charts and dashboarding.
CREATE OR REPLACE TABLE `{{ project_id }}.{{ mart_dataset }}.country_daily`
PARTITION BY event_dt
CLUSTER BY country
AS
SELECT
  event_dt,
  country,
  COUNT(*) AS total_events,
  COUNT(DISTINCT user_pseudo_id) AS users,
  COUNT(DISTINCT session_key) AS sessions,
  COUNT(DISTINCT IF(event_name = 'first_visit', user_pseudo_id, NULL)) AS new_users,

  COUNTIF(event_name = 'view_item') AS item_views,
  COUNTIF(event_name = 'add_to_cart') AS cart_events,
  COUNTIF(event_name = 'begin_checkout') AS checkout_events,
  COUNTIF(event_name = 'purchase') AS purchases,
  COUNT(DISTINCT IF(event_name = 'purchase', user_pseudo_id, NULL)) AS purchasers,
  SUM(IF(event_name = 'purchase', COALESCE(purchase_revenue_in_usd, purchase_revenue, 0), 0)) AS revenue,

  SAFE_DIVIDE(COUNT(DISTINCT IF(event_name = 'purchase', user_pseudo_id, NULL)), COUNT(DISTINCT user_pseudo_id)) AS conversion_rate,
  SAFE_DIVIDE(COUNTIF(event_name = 'add_to_cart'), COUNTIF(event_name = 'view_item')) AS view_to_cart_rate,
  SAFE_DIVIDE(COUNTIF(event_name = 'begin_checkout'), COUNTIF(event_name = 'add_to_cart')) AS cart_to_checkout_rate,
  SAFE_DIVIDE(COUNTIF(event_name = 'purchase'), COUNTIF(event_name = 'add_to_cart')) AS cart_to_purchase_rate,
  SAFE_DIVIDE(COUNTIF(event_name = 'purchase'), COUNTIF(event_name = 'begin_checkout')) AS checkout_to_purchase_rate,
  SAFE_DIVIDE(SUM(IF(event_name = 'purchase', COALESCE(purchase_revenue_in_usd, purchase_revenue, 0), 0)), COUNTIF(event_name = 'purchase')) AS aov,
  SAFE_DIVIDE(COUNT(*), COUNT(DISTINCT user_pseudo_id)) AS engagement_per_user
FROM `{{ project_id }}.{{ staging_dataset }}.stg_events`
WHERE country NOT IN ('Unknown', '<Other>')
GROUP BY event_dt, country;
