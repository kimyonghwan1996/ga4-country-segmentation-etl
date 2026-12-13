-- Mart layer: country-level features for segmentation.
CREATE OR REPLACE TABLE `{{ project_id }}.{{ mart_dataset }}.country_features`
CLUSTER BY country
AS
WITH events AS (
  SELECT *
  FROM `{{ project_id }}.{{ staging_dataset }}.stg_events`
  WHERE country NOT IN ('Unknown', '<Other>')
),
user_journey AS (
  SELECT
    country,
    user_pseudo_id,
    MIN(event_ts) AS first_event_ts,
    MIN(IF(event_name = 'purchase', event_ts, NULL)) AS first_purchase_ts,
    COUNT(*) AS user_event_count,
    COUNTIF(event_name = 'view_item') AS user_item_views,
    COUNTIF(event_name = 'add_to_cart') AS user_cart_events,
    COUNTIF(event_name = 'begin_checkout') AS user_checkout_events,
    COUNTIF(event_name = 'purchase') AS user_purchase_events,
    SUM(IF(event_name = 'purchase', COALESCE(purchase_revenue_in_usd, purchase_revenue, 0), 0)) AS user_revenue
  FROM events
  GROUP BY country, user_pseudo_id
),
country_base AS (
  SELECT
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
    COUNT(DISTINCT IF(event_name = 'purchase', transaction_id, NULL)) AS transactions
  FROM events
  GROUP BY country
),
journey_metrics AS (
  SELECT
    country,
    AVG(IF(first_purchase_ts IS NULL, NULL, TIMESTAMP_DIFF(first_purchase_ts, first_event_ts, HOUR) / 24.0)) AS avg_days_to_purchase,
    APPROX_QUANTILES(IF(first_purchase_ts IS NULL, NULL, TIMESTAMP_DIFF(first_purchase_ts, first_event_ts, HOUR) / 24.0), 100)[SAFE_OFFSET(50)] AS median_days_to_purchase,
    AVG(user_event_count) AS avg_events_per_user_journey,
    AVG(IF(user_purchase_events > 0, user_event_count, NULL)) AS avg_events_before_purchase_user,
    SAFE_DIVIDE(COUNTIF(user_cart_events > 0 AND user_purchase_events = 0), COUNTIF(user_cart_events > 0)) AS cart_user_abandonment_rate,
    SAFE_DIVIDE(COUNTIF(user_checkout_events > 0 AND user_purchase_events = 0), COUNTIF(user_checkout_events > 0)) AS checkout_user_abandonment_rate
  FROM user_journey
  GROUP BY country
),
item_metrics AS (
  SELECT
    country,
    COUNT(DISTINCT IF(event_name = 'view_item', item_name, NULL)) AS viewed_item_diversity,
    COUNT(DISTINCT IF(event_name = 'purchase', item_name, NULL)) AS purchased_item_diversity,
    SAFE_DIVIDE(COUNT(DISTINCT IF(event_name = 'purchase', item_name, NULL)), COUNT(DISTINCT IF(event_name = 'view_item', item_name, NULL))) AS item_diversity_purchase_ratio
  FROM `{{ project_id }}.{{ staging_dataset }}.stg_items`
  WHERE country NOT IN ('Unknown', '<Other>')
  GROUP BY country
)
SELECT
  b.country,
  b.total_events,
  b.users,
  b.sessions,
  b.new_users,
  b.item_views,
  b.cart_events,
  b.checkout_events,
  b.purchases,
  b.purchasers,
  b.transactions,
  b.revenue,

  SAFE_DIVIDE(b.purchasers, b.users) AS conversion_rate,
  SAFE_DIVIDE(b.cart_events, b.item_views) AS view_to_cart_rate,
  SAFE_DIVIDE(b.checkout_events, b.cart_events) AS cart_to_checkout_rate,
  SAFE_DIVIDE(b.purchases, b.cart_events) AS cart_to_purchase_rate,
  SAFE_DIVIDE(b.purchases, b.checkout_events) AS checkout_to_purchase_rate,
  SAFE_DIVIDE(b.revenue, b.purchases) AS aov,
  SAFE_DIVIDE(b.revenue, b.users) AS revenue_per_user,
  SAFE_DIVIDE(b.total_events, b.users) AS engagement_per_user,
  SAFE_DIVIDE(b.new_users, b.users) AS new_user_rate,

  -- High score: users show interest but do not complete purchase.
  SAFE_DIVIDE(b.cart_events, b.item_views) * (1 - SAFE_DIVIDE(b.purchases, b.cart_events)) AS hesitation_score,

  j.avg_days_to_purchase,
  j.median_days_to_purchase,
  j.avg_events_per_user_journey,
  j.avg_events_before_purchase_user,
  j.cart_user_abandonment_rate,
  j.checkout_user_abandonment_rate,

  i.viewed_item_diversity,
  i.purchased_item_diversity,
  i.item_diversity_purchase_ratio
FROM country_base AS b
LEFT JOIN journey_metrics AS j USING (country)
LEFT JOIN item_metrics AS i USING (country)
WHERE b.users >= {{ min_country_users }};
