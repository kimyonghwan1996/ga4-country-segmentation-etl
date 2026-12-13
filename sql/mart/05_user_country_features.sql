-- Mart layer: user-level features evaluated inside the user's primary country context.
-- Why: a "high potential" user in a small but efficient market should not be judged by the same
-- absolute thresholds as a user in a large mature market.
CREATE OR REPLACE TABLE `{{ project_id }}.{{ mart_dataset }}.user_country_features`
CLUSTER BY country, country_segment
AS
WITH events AS (
  SELECT *
  FROM `{{ project_id }}.{{ staging_dataset }}.stg_events`
  WHERE country NOT IN ('Unknown', '<Other>')
),
user_country_events AS (
  SELECT
    user_pseudo_id,
    country,
    MIN(event_ts) AS first_event_ts,
    MAX(event_ts) AS last_event_ts,
    COUNT(*) AS event_count,
    COUNT(DISTINCT event_dt) AS active_days,
    COUNT(DISTINCT session_key) AS sessions,
    COUNTIF(event_name = 'first_visit') AS first_visit_events,
    COUNTIF(event_name = 'view_item') AS item_views,
    COUNTIF(event_name = 'add_to_cart') AS cart_events,
    COUNTIF(event_name = 'begin_checkout') AS checkout_events,
    COUNTIF(event_name = 'purchase') AS purchase_events,
    COUNT(DISTINCT IF(event_name = 'purchase', transaction_id, NULL)) AS transactions,
    SUM(IF(event_name = 'purchase', COALESCE(purchase_revenue_in_usd, purchase_revenue, 0), 0)) AS revenue,
    MIN(IF(event_name = 'purchase', event_ts, NULL)) AS first_purchase_ts,
    COUNTIF(event_name = 'page_view') AS page_views,
    COUNTIF(event_name = 'scroll') AS scroll_events,
    COUNTIF(event_name = 'user_engagement') AS engagement_events
  FROM events
  GROUP BY user_pseudo_id, country
),
user_country_items AS (
  SELECT
    user_pseudo_id,
    country,
    COUNT(DISTINCT IF(event_name = 'view_item', item_id, NULL)) AS viewed_items,
    COUNT(DISTINCT IF(event_name = 'purchase', item_id, NULL)) AS purchased_items,
    COUNT(DISTINCT IF(event_name = 'view_item', item_category, NULL)) AS viewed_categories,
    COUNT(DISTINCT IF(event_name = 'purchase', item_category, NULL)) AS purchased_categories,
    AVG(IF(event_name = 'view_item', price, NULL)) AS avg_viewed_item_price,
    SUM(IF(event_name = 'purchase', price * quantity, 0)) AS item_level_revenue
  FROM `{{ project_id }}.{{ staging_dataset }}.stg_items`
  WHERE country NOT IN ('Unknown', '<Other>')
  GROUP BY user_pseudo_id, country
),
primary_country AS (
  SELECT
    *,
    ROW_NUMBER() OVER (
      PARTITION BY user_pseudo_id
      ORDER BY event_count DESC, revenue DESC, last_event_ts DESC, country
    ) AS country_rank
  FROM user_country_events
),
base AS (
  SELECT
    p.user_pseudo_id,
    p.country,
    c.country_segment,
    c.recommended_action AS country_recommended_action,
    c.conversion_rate AS country_conversion_rate,
    c.view_to_cart_rate AS country_view_to_cart_rate,
    c.cart_to_purchase_rate AS country_cart_to_purchase_rate,
    c.checkout_to_purchase_rate AS country_checkout_to_purchase_rate,
    c.aov AS country_aov,
    c.revenue_per_user AS country_revenue_per_user,
    c.engagement_per_user AS country_engagement_per_user,
    c.hesitation_score AS country_hesitation_score,

    p.first_event_ts,
    p.last_event_ts,
    p.event_count,
    p.active_days,
    p.sessions,
    p.first_visit_events,
    p.item_views,
    p.cart_events,
    p.checkout_events,
    p.purchase_events,
    p.transactions,
    p.revenue,
    p.first_purchase_ts,
    p.page_views,
    p.scroll_events,
    p.engagement_events,

    COALESCE(i.viewed_items, 0) AS viewed_items,
    COALESCE(i.purchased_items, 0) AS purchased_items,
    COALESCE(i.viewed_categories, 0) AS viewed_categories,
    COALESCE(i.purchased_categories, 0) AS purchased_categories,
    i.avg_viewed_item_price,
    COALESCE(i.item_level_revenue, 0) AS item_level_revenue
  FROM primary_country AS p
  LEFT JOIN user_country_items AS i
    ON p.user_pseudo_id = i.user_pseudo_id
   AND p.country = i.country
  LEFT JOIN `{{ project_id }}.{{ mart_dataset }}.country_segments` AS c
    ON p.country = c.country
  WHERE p.country_rank = 1
),
scored AS (
  SELECT
    *,
    SAFE_DIVIDE(event_count, sessions) AS events_per_session,
    SAFE_DIVIDE(item_views, sessions) AS item_views_per_session,
    SAFE_DIVIDE(cart_events, item_views) AS user_view_to_cart_rate,
    SAFE_DIVIDE(checkout_events, cart_events) AS user_cart_to_checkout_rate,
    SAFE_DIVIDE(purchase_events, cart_events) AS user_cart_to_purchase_rate,
    SAFE_DIVIDE(purchase_events, checkout_events) AS user_checkout_to_purchase_rate,
    SAFE_DIVIDE(revenue, NULLIF(transactions, 0)) AS user_aov,
    SAFE_DIVIDE(revenue, sessions) AS revenue_per_session,
    SAFE_DIVIDE(revenue, event_count) AS revenue_per_event,
    IF(first_purchase_ts IS NULL, NULL, TIMESTAMP_DIFF(first_purchase_ts, first_event_ts, HOUR) / 24.0) AS days_to_first_purchase,
    TIMESTAMP_DIFF((SELECT MAX(last_event_ts) FROM base), last_event_ts, DAY) AS days_since_last_seen,

    -- Raw user behavioral scores before country-relative normalization.
    LEAST(1.0,
      0.25 * IF(item_views > 0, 1, 0)
      + 0.30 * LEAST(SAFE_DIVIDE(cart_events, NULLIF(item_views, 0)), 1.0)
      + 0.25 * IF(checkout_events > 0, 1, 0)
      + 0.20 * IF(purchase_events > 0, 1, 0)
    ) AS purchase_intent_raw,

    LEAST(1.0,
      0.35 * IF(cart_events > 0 AND purchase_events = 0, 1, 0)
      + 0.35 * IF(checkout_events > 0 AND purchase_events = 0, 1, 0)
      + 0.30 * LEAST(SAFE_DIVIDE(cart_events, NULLIF(item_views, 0)), 1.0)
    ) AS hesitation_raw
  FROM base
),
country_relative AS (
  SELECT
    *,
    PERCENT_RANK() OVER (PARTITION BY country ORDER BY event_count) AS event_count_pct_in_country,
    PERCENT_RANK() OVER (PARTITION BY country ORDER BY events_per_session) AS engagement_pct_in_country,
    PERCENT_RANK() OVER (PARTITION BY country ORDER BY purchase_intent_raw) AS intent_pct_in_country,
    PERCENT_RANK() OVER (PARTITION BY country ORDER BY revenue) AS value_pct_in_country,
    PERCENT_RANK() OVER (PARTITION BY country ORDER BY hesitation_raw) AS hesitation_pct_in_country,
    1 - PERCENT_RANK() OVER (PARTITION BY country ORDER BY days_since_last_seen) AS recency_pct_in_country
  FROM scored
),
weights AS (
  SELECT
    *,
    CASE country_segment
      WHEN '핵심 수익 시장' THEN 1.10
      WHEN '관심 높지만 구매 낮은 시장' THEN 1.25
      WHEN '결제 누수 시장' THEN 1.15
      WHEN '소규모 고효율 시장' THEN 1.20
      WHEN '탐색형 시장' THEN 1.10
      ELSE 1.00
    END AS market_opportunity_weight,

    CASE country_segment
      WHEN '핵심 수익 시장' THEN 1.15
      WHEN '소규모 고효율 시장' THEN 1.25
      ELSE 1.00
    END AS value_weight,

    CASE country_segment
      WHEN '관심 높지만 구매 낮은 시장' THEN 1.30
      WHEN '탐색형 시장' THEN 1.20
      ELSE 1.00
    END AS intent_weight,

    CASE country_segment
      WHEN '탐색형 시장' THEN 1.25
      WHEN '관심 높지만 구매 낮은 시장' THEN 1.10
      ELSE 1.00
    END AS engagement_weight,

    CASE country_segment
      WHEN '결제 누수 시장' THEN 1.35
      WHEN '관심 높지만 구매 낮은 시장' THEN 1.20
      ELSE 1.00
    END AS hesitation_weight
  FROM country_relative
)
SELECT
  *,
  ROUND(100 * LEAST(1.0, market_opportunity_weight * SAFE_DIVIDE(
    0.30 * intent_pct_in_country * intent_weight
    + 0.25 * engagement_pct_in_country * engagement_weight
    + 0.20 * recency_pct_in_country
    + 0.15 * value_pct_in_country * value_weight
    + 0.10 * hesitation_pct_in_country * hesitation_weight,
    0.30 * intent_weight
    + 0.25 * engagement_weight
    + 0.20
    + 0.15 * value_weight
    + 0.10 * hesitation_weight
  )), 2) AS weighted_user_potential_score
FROM weights;
