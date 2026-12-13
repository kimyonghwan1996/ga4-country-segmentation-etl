-- Raw layer: preserve the GA4 export shape and add only operational metadata.
{{ config(partition_by={'field': 'event_dt', 'data_type': 'date'}, cluster_by=['country', 'event_name'], alias='events') }}

SELECT
  source_events.*,
  PARSE_DATE('%Y%m%d', source_events.event_date) AS event_dt,
  COALESCE(NULLIF(source_events.geo.country, ''), 'Unknown') AS country,
  CURRENT_TIMESTAMP() AS _loaded_at,
  '{{ invocation_id }}' AS _run_id
FROM {{ source('ga4', 'events') }} AS source_events
WHERE _TABLE_SUFFIX BETWEEN '{{ var('start_date') | replace('-', '') }}' AND '{{ var('end_date') | replace('-', '') }}'
