from __future__ import annotations

from dataclasses import asdict
from datetime import datetime, timezone
from pathlib import Path
from typing import Iterable

from jinja2 import Environment, FileSystemLoader, StrictUndefined

from ga4_etl.config import AppConfig

SQL_STEP_FILES: dict[str, list[str]] = {
    "raw": [
        "raw/01_raw_events.sql",
    ],
    "staging": [
        "staging/01_stg_events.sql",
        "staging/02_stg_items.sql",
        "staging/03_stg_sessions.sql",
    ],
    "mart": [
        "mart/01_country_daily.sql",
        "mart/02_country_features.sql",
        "mart/03_country_segments.sql",
        "mart/04_country_segment_summary.sql",
        "mart/05_user_country_features.sql",
        "mart/06_user_segments.sql",
        "mart/07_user_segment_summary.sql",
    ],
    "ml": [
        "ml/01_country_kmeans_model.sql",
        "ml/02_country_kmeans_segments.sql",
    ],
}


def expand_steps(steps: str) -> list[str]:
    selected = [s.strip().lower() for s in steps.split(",") if s.strip()]
    if selected == ["all"]:
        return ["raw", "staging", "mart"]

    invalid = sorted(set(selected) - set(SQL_STEP_FILES))
    if invalid:
        raise ValueError(f"Unknown step(s): {', '.join(invalid)}")
    return selected


class SqlRenderer:
    def __init__(self, sql_dir: str | Path, config: AppConfig) -> None:
        self.sql_dir = Path(sql_dir)
        self.config = config
        self.env = Environment(
            loader=FileSystemLoader(str(self.sql_dir)),
            undefined=StrictUndefined,
            keep_trailing_newline=True,
        )

    def render_many(self, steps: Iterable[str]) -> list[tuple[str, str]]:
        rendered: list[tuple[str, str]] = []
        run_id = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")

        context = self._context(run_id=run_id)
        for step in steps:
            for file_name in SQL_STEP_FILES[step]:
                template = self.env.get_template(file_name)
                rendered.append((file_name, template.render(**context)))
        return rendered

    def _context(self, *, run_id: str) -> dict:
        cfg = self.config
        return {
            "project_id": cfg.project_id,
            "location": cfg.location,
            "source_project": cfg.source.project,
            "source_dataset": cfg.source.dataset,
            "source_table_prefix": cfg.source.table_prefix,
            "start_date": cfg.source.start_date,
            "end_date": cfg.source.end_date,
            "start_date_nodash": cfg.source.start_date_nodash,
            "end_date_nodash": cfg.source.end_date_nodash,
            "raw_dataset": cfg.target.raw_dataset,
            "staging_dataset": cfg.target.staging_dataset,
            "mart_dataset": cfg.target.mart_dataset,
            "min_country_users": cfg.segmentation.min_country_users,
            "run_id": run_id,
            "config": asdict(cfg),
        }
