from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime
from pathlib import Path
from typing import Any

import yaml


@dataclass(frozen=True)
class SourceConfig:
    project: str
    dataset: str
    table_prefix: str
    start_date: str
    end_date: str

    @property
    def start_date_nodash(self) -> str:
        return _to_nodash(self.start_date)

    @property
    def end_date_nodash(self) -> str:
        return _to_nodash(self.end_date)


@dataclass(frozen=True)
class TargetConfig:
    raw_dataset: str
    staging_dataset: str
    mart_dataset: str


@dataclass(frozen=True)
class SegmentationConfig:
    min_country_users: int = 30


@dataclass(frozen=True)
class BigQueryConfig:
    max_bytes_billed: int | None = None


@dataclass(frozen=True)
class AppConfig:
    project_id: str
    location: str
    source: SourceConfig
    target: TargetConfig
    segmentation: SegmentationConfig
    bigquery: BigQueryConfig


def load_config(path: str | Path) -> AppConfig:
    config_path = Path(path)
    if not config_path.exists():
        raise FileNotFoundError(f"Config file not found: {config_path}")

    with config_path.open("r", encoding="utf-8") as f:
        raw: dict[str, Any] = yaml.safe_load(f)

    return AppConfig(
        project_id=raw["project_id"],
        location=raw.get("location", "US"),
        source=SourceConfig(**raw["source"]),
        target=TargetConfig(**raw["target"]),
        segmentation=SegmentationConfig(**raw.get("segmentation", {})),
        bigquery=BigQueryConfig(**raw.get("bigquery", {})),
    )


def _to_nodash(value: str) -> str:
    return datetime.strptime(value, "%Y-%m-%d").strftime("%Y%m%d")
