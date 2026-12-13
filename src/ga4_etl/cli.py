from __future__ import annotations

import argparse
from pathlib import Path

from rich.console import Console
from rich.panel import Panel
from rich.syntax import Syntax

from ga4_etl.bq import BigQueryRunner
from ga4_etl.config import load_config
from ga4_etl.sql_runner import SqlRenderer, expand_steps

console = Console()


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Load GA4 BigQuery data through raw-staging-mart layers."
    )
    parser.add_argument("--config", default="config.yaml", help="Path to YAML config file")
    parser.add_argument(
        "--steps",
        default="all",
        help="Comma-separated steps: raw,staging,mart,ml or all",
    )
    parser.add_argument("--dry-run", action="store_true", help="Estimate BigQuery bytes without running")
    parser.add_argument("--print-sql", action="store_true", help="Print rendered SQL before execution")
    parser.add_argument(
        "--skip-create-datasets",
        action="store_true",
        help="Do not create target datasets automatically",
    )
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    config = load_config(args.config)
    steps = expand_steps(args.steps)

    project_root = Path(__file__).resolve().parents[2]
    sql_dir = project_root / "sql"

    renderer = SqlRenderer(sql_dir=sql_dir, config=config)
    queries = renderer.render_many(steps)

    console.print(
        Panel.fit(
            f"Project: {config.project_id}\n"
            f"Location: {config.location}\n"
            f"Steps: {', '.join(steps)}\n"
            f"Date range: {config.source.start_date} ~ {config.source.end_date}",
            title="GA4 ETL",
        )
    )

    if args.print_sql:
        for sql_name, sql in queries:
            console.rule(sql_name)
            console.print(Syntax(sql, "sql", theme="ansi_dark"))

    runner = BigQueryRunner(config)
    if not args.skip_create_datasets and not args.dry_run:
        runner.ensure_datasets()

    for sql_name, sql in queries:
        runner.run_query(sql, sql_name=sql_name, dry_run=args.dry_run)


if __name__ == "__main__":
    main()
