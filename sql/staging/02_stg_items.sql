-- Staging layer: one row per event-item. Use this table for product and basket analysis.
CREATE OR REPLACE TABLE `{{ project_id }}.{{ staging_dataset }}.stg_items`
PARTITION BY event_dt
CLUSTER BY country, event_name, item_category
AS
WITH event_with_session AS (
  SELECT
    e.*,
    (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_id' LIMIT 1) AS ga_session_id,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'transaction_id' LIMIT 1) AS transaction_id
  FROM `{{ project_id }}.{{ raw_dataset }}.events` AS e
)
SELECT
  FARM_FINGERPRINT(CONCAT(
    COALESCE(e.user_pseudo_id, ''), '|',
    CAST(e.event_timestamp AS STRING), '|',
    COALESCE(e.event_name, ''), '|',
    COALESCE(CAST(e.ga_session_id AS STRING), '')
  )) AS event_key,
  e.event_dt,
  e.event_date,
  TIMESTAMP_MICROS(e.event_timestamp) AS event_ts,
  e.event_timestamp,
  e.event_name,
  e.user_pseudo_id,
  e.ga_session_id,
  IF(
    e.ga_session_id IS NULL,
    CONCAT(COALESCE(e.user_pseudo_id, 'unknown'), '-no-session-', e.event_date),
    CONCAT(COALESCE(e.user_pseudo_id, 'unknown'), '-', CAST(e.ga_session_id AS STRING))
  ) AS session_key,
  e.transaction_id,
  e.country,
  e.geo.region AS region,
  e.geo.city AS city,
  e.device.category AS device_category,
  item_index,
  item.item_id,
  item.item_name,
  item.item_brand,
  item.item_variant,
  item.item_category,
  item.item_category2,
  item.item_category3,
  item.item_category4,
  item.item_category5,
  item.price,
  item.quantity,
  item.item_revenue,
  item.item_revenue_in_usd,
  SAFE_MULTIPLY(item.price, item.quantity) AS estimated_item_value,
  e._loaded_at,
  e._run_id
FROM event_with_session AS e,
UNNEST(e.items) AS item WITH OFFSET AS item_index
WHERE ARRAY_LENGTH(e.items) > 0;
