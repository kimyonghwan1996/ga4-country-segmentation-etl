from __future__ import annotations

from dataclasses import dataclass

from google.api_core.exceptions import Conflict
from google.cloud import bigquery
from rich.console import Console

from ga4_etl.config import AppConfig

console = Console()


@dataclass
class QueryResult:
    sql_name: str
    total_bytes_processed: int | None
    total_bytes_billed: int | None


class BigQueryRunner:
    def __init__(self, config: AppConfig) -> None:
        self.config = config
        self.client = bigquery.Client(
            project=config.project_id,
            location=config.location,
        )

    def ensure_datasets(self) -> None:
        for dataset_id in [
            self.config.target.raw_dataset,
            self.config.target.staging_dataset,
            self.config.target.mart_dataset,
        ]:
            dataset_ref = f"{self.config.project_id}.{dataset_id}"
            dataset = bigquery.Dataset(dataset_ref)
            dataset.location = self.config.location
            try:
                self.client.create_dataset(dataset)
                console.print(f"[green]Created dataset[/green] {dataset_ref}")
            except Conflict:
                console.print(f"[dim]Dataset exists[/dim] {dataset_ref}")

    def run_query(self, sql: str, *, sql_name: str, dry_run: bool = False) -> QueryResult:
        job_config = bigquery.QueryJobConfig(
            use_legacy_sql=False,
            dry_run=dry_run,
            use_query_cache=False,
        )

        if self.config.bigquery.max_bytes_billed is not None:
            job_config.maximum_bytes_billed = self.config.bigquery.max_bytes_billed

        if dry_run:
            job = self.client.query(sql, job_config=job_config, location=self.config.location)
            console.print(
                f"[yellow]DRY RUN[/yellow] {sql_name}: "
                f"{_format_bytes(job.total_bytes_processed)} processed"
            )
            return QueryResult(
                sql_name=sql_name,
                total_bytes_processed=job.total_bytes_processed,
                total_bytes_billed=None,
            )

        console.print(f"[cyan]Running[/cyan] {sql_name}")
        job = self.client.query(sql, job_config=job_config, location=self.config.location)
        job.result()
        console.print(
            f"[green]Done[/green] {sql_name}: "
            f"{_format_bytes(job.total_bytes_processed)} processed, "
            f"{_format_bytes(job.total_bytes_billed)} billed"
        )
        return QueryResult(
            sql_name=sql_name,
            total_bytes_processed=job.total_bytes_processed,
            total_bytes_billed=job.total_bytes_billed,
        )


def _format_bytes(value: int | None) -> str:
    if value is None:
        return "n/a"
    units = ["B", "KB", "MB", "GB", "TB"]
    size = float(value)
    for unit in units:
        if size < 1024 or unit == units[-1]:
            return f"{size:,.2f} {unit}"
        size /= 1024
    return f"{value:,} B"
