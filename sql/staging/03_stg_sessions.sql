-- Staging layer: one row per user/session.
CREATE OR REPLACE TABLE `{{ project_id }}.{{ staging_dataset }}.stg_sessions`
PARTITION BY session_start_dt
CLUSTER BY country, device_category
AS
SELECT
  session_key,
  user_pseudo_id,
  MIN(event_ts) AS session_start_ts,
  DATE(MIN(event_ts)) AS session_start_dt,
  MAX(event_ts) AS session_end_ts,
  TIMESTAMP_DIFF(MAX(event_ts), MIN(event_ts), SECOND) AS session_duration_sec,

  ARRAY_AGG(country IGNORE NULLS ORDER BY event_ts LIMIT 1)[SAFE_OFFSET(0)] AS country,
  ARRAY_AGG(region IGNORE NULLS ORDER BY event_ts LIMIT 1)[SAFE_OFFSET(0)] AS region,
  ARRAY_AGG(city IGNORE NULLS ORDER BY event_ts LIMIT 1)[SAFE_OFFSET(0)] AS city,
  ARRAY_AGG(device_category IGNORE NULLS ORDER BY event_ts LIMIT 1)[SAFE_OFFSET(0)] AS device_category,
  ARRAY_AGG(user_source IGNORE NULLS ORDER BY event_ts LIMIT 1)[SAFE_OFFSET(0)] AS user_source,
  ARRAY_AGG(user_medium IGNORE NULLS ORDER BY event_ts LIMIT 1)[SAFE_OFFSET(0)] AS user_medium,
  ARRAY_AGG(user_campaign IGNORE NULLS ORDER BY event_ts LIMIT 1)[SAFE_OFFSET(0)] AS user_campaign,

  COUNT(*) AS event_count,
  COUNTIF(event_name = 'view_item') AS item_view_events,
  COUNTIF(event_name = 'add_to_cart') AS add_to_cart_events,
  COUNTIF(event_name = 'begin_checkout') AS begin_checkout_events,
  COUNTIF(event_name = 'purchase') AS purchase_events,
  SUM(COALESCE(purchase_revenue_in_usd, purchase_revenue, 0)) AS revenue
FROM `{{ project_id }}.{{ staging_dataset }}.stg_events`
GROUP BY session_key, user_pseudo_id;
