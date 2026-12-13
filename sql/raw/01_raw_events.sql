-- Raw layer: preserve the GA4 export shape and add only operational metadata.
CREATE OR REPLACE TABLE `{{ project_id }}.{{ raw_dataset }}.events`
PARTITION BY event_dt
CLUSTER BY country, event_name
AS
SELECT
  source_events.*,
  PARSE_DATE('%Y%m%d', source_events.event_date) AS event_dt,
  COALESCE(NULLIF(source_events.geo.country, ''), 'Unknown') AS country,
  CURRENT_TIMESTAMP() AS _loaded_at,
  '{{ run_id }}' AS _run_id
FROM `{{ source_project }}.{{ source_dataset }}.{{ source_table_prefix }}*` AS source_events
WHERE _TABLE_SUFFIX BETWEEN '{{ start_date_nodash }}' AND '{{ end_date_nodash }}';
