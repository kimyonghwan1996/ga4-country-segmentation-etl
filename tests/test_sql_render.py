from pathlib import Path

from ga4_etl.config import load_config
from ga4_etl.sql_runner import SqlRenderer, expand_steps


def test_expand_all_steps():
    assert expand_steps("all") == ["raw", "staging", "mart"]


def test_render_raw_sql():
    root = Path(__file__).resolve().parents[1]
    cfg = load_config(root / "config.example.yaml")
    renderer = SqlRenderer(root / "sql", cfg)
    rendered = renderer.render_many(["raw"])
    assert len(rendered) == 1
    _, sql = rendered[0]
    assert "bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*" in sql
    assert "CREATE OR REPLACE TABLE" in sql
