"""Download EIA data for a range of days and save it as raw JSON, one file per day.

Daily run (reloads the last 7 days, because EIA revises recent data):
    uv run --env-file .env python -m ingestion.extract
Backfill:
    uv run --env-file .env python -m ingestion.extract --start 2024-01-01 --end 2026-12-20
"""

import argparse
import json
import os
from collections import defaultdict
from datetime import UTC, date, datetime, timedelta
from pathlib import Path

from ingestion.datasets import DATASETS, Dataset
from ingestion.eia import fetch_all, make_session

DEFAULT_RELOAD_DAYS = 7


def month_chunks(start: date, end: date) -> list[tuple[date, date]]:
    """Split a range into calendar months, so each request stays a sensible size."""
    chunks = []
    chunk_start = start
    while chunk_start <= end:
        next_month = (chunk_start.replace(day=1) + timedelta(days=32)).replace(day=1)
        chunk_end = min(end, next_month - timedelta(days=1))
        chunks.append((chunk_start, chunk_end))
        chunk_start = next_month
    return chunks


def requests_for(dataset: Dataset, start: date, end: date) -> list[tuple[date, date]]:
    """The date ranges to request for one dataset."""
    if dataset.frequency == "monthly":
        # A few thousand rows in total, so one ranged request is enough.
        return [(min(start, end - timedelta(days=dataset.min_reload_days)), end)]
    return month_chunks(start, end)


def write_json(path: Path, payload: dict) -> None:
    """Write to a temporary file, then swap it in, so a crash never leaves half a file."""
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(".json.tmp")
    tmp.write_text(json.dumps(payload))
    os.replace(tmp, path)


def extract(start: date, end: date, out_dir: Path, api_key: str) -> int:
    """Download every dataset for start..end. Returns the number of API calls made."""
    session = make_session()
    calls = 0
    for dataset in DATASETS.values():
        for chunk_start, chunk_end in requests_for(dataset, start, end):
            params = dataset.params(chunk_start, chunk_end)
            rows, pages = fetch_all(session, api_key, dataset.route, params)
            calls += pages
            fetched_at = datetime.now(UTC).isoformat(timespec="seconds")

            by_partition = defaultdict(list)
            for row in rows:
                by_partition[dataset.partition(row)].append(row)

            # The same day always goes to the same path, so a rerun replaces
            # the file instead of adding a duplicate.
            for partition, part_rows in sorted(by_partition.items()):
                write_json(
                    out_dir / dataset.name / f"{partition}.json",
                    {
                        "dataset": dataset.name,
                        "route": dataset.route,
                        "partition": partition,
                        "params": params,  # the API key is not part of params
                        "fetched_at": fetched_at,
                        "row_count": len(part_rows),
                        "rows": part_rows,
                    },
                )
            print(
                f"{dataset.name} {chunk_start}..{chunk_end}: {len(rows)} rows, "
                f"{pages} call(s), {len(by_partition)} file(s)"
            )
    print(f"Done: {calls} API calls")
    return calls


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--start", type=date.fromisoformat, help="first day, YYYY-MM-DD")
    parser.add_argument("--end", type=date.fromisoformat, help="last day, YYYY-MM-DD")
    parser.add_argument("--out", default="data/landing", type=Path, help="output folder")
    args = parser.parse_args()

    end = args.end or datetime.now(UTC).date()
    start = args.start or end - timedelta(days=DEFAULT_RELOAD_DAYS - 1)
    if start > end:
        raise SystemExit("--start must be on or before --end")

    api_key = os.environ.get("EIA_API_KEY")
    if not api_key:
        raise SystemExit("EIA_API_KEY is not set. Run with: uv run --env-file .env ...")
    extract(start, end, args.out, api_key)


if __name__ == "__main__":
    main()