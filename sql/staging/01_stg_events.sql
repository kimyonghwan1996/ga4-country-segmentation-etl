-- Staging layer: one row per GA4 event with commonly used nested parameters extracted.
CREATE OR REPLACE TABLE `{{ project_id }}.{{ staging_dataset }}.stg_events`
PARTITION BY event_dt
CLUSTER BY country, event_name
AS
WITH extracted AS (
  SELECT
    event_dt,
    event_date,
    TIMESTAMP_MICROS(event_timestamp) AS event_ts,
    event_timestamp,
    event_name,
    user_pseudo_id,

    (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_id' LIMIT 1) AS ga_session_id,
    (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_number' LIMIT 1) AS ga_session_number,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'page_location' LIMIT 1) AS page_location,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'page_title' LIMIT 1) AS page_title,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'currency' LIMIT 1) AS currency,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'transaction_id' LIMIT 1) AS transaction_id,

    country,
    geo.continent AS continent,
    geo.sub_continent AS sub_continent,
    geo.region AS region,
    geo.city AS city,

    device.category AS device_category,
    device.operating_system AS operating_system,
    device.language AS device_language,
    platform,

    traffic_source.source AS user_source,
    traffic_source.medium AS user_medium,
    traffic_source.name AS user_campaign,

    ecommerce.total_item_quantity AS total_item_quantity,
    ecommerce.purchase_revenue AS purchase_revenue,
    ecommerce.purchase_revenue_in_usd AS purchase_revenue_in_usd,
    ecommerce.unique_items AS unique_items,

    ARRAY_LENGTH(items) AS items_count,
    _loaded_at,
    _run_id
  FROM `{{ project_id }}.{{ raw_dataset }}.events`
)
SELECT
  FARM_FINGERPRINT(CONCAT(
    COALESCE(user_pseudo_id, ''), '|',
    CAST(event_timestamp AS STRING), '|',
    COALESCE(event_name, ''), '|',
    COALESCE(CAST(ga_session_id AS STRING), '')
  )) AS event_key,
  event_dt,
  event_date,
  event_ts,
  event_timestamp,
  event_name,
  user_pseudo_id,
  ga_session_id,
  IF(
    ga_session_id IS NULL,
    CONCAT(COALESCE(user_pseudo_id, 'unknown'), '-no-session-', event_date),
    CONCAT(COALESCE(user_pseudo_id, 'unknown'), '-', CAST(ga_session_id AS STRING))
  ) AS session_key,
  ga_session_number,
  page_location,
  page_title,
  currency,
  transaction_id,
  country,
  continent,
  sub_continent,
  region,
  city,
  device_category,
  operating_system,
  device_language,
  platform,
  user_source,
  user_medium,
  user_campaign,
  total_item_quantity,
  purchase_revenue,
  purchase_revenue_in_usd,
  unique_items,
  items_count,
  _loaded_at,
  _run_id
FROM extracted;
