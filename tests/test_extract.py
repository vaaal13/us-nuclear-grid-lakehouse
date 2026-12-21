import json
from datetime import date

from ingestion import extract as extract_module
from ingestion.datasets import DATASETS
from ingestion.extract import extract, month_chunks, requests_for


def test_month_chunks_split_at_month_ends():
    chunks = month_chunks(date(2024, 1, 15), date(2024, 3, 2))

    assert chunks == [
        (date(2024, 1, 15), date(2024, 1, 31)),
        (date(2024, 2, 1), date(2024, 2, 29)),
        (date(2024, 3, 1), date(2024, 3, 2)),
    ]


def test_a_full_backfill_stays_near_the_call_budget():
    # 36 months: one chunk each, so each dataset needs roughly 36 requests
    # plus extra pages, instead of one request per day.
    assert len(month_chunks(date(2024, 1, 1), date(2026, 12, 31))) == 36


def test_monthly_data_is_refreshed_even_on_a_short_run():
    generators = DATASETS["nuclear_generators_monthly"]

    [(start, end)] = requests_for(generators, date(2026, 12, 15), date(2026, 12, 21))
    params = dict(generators.params(start, end))

    assert params["start"] == "2026-06"
    assert params["end"] == "2026-12"


def test_rows_are_split_into_one_file_per_day_and_reruns_replace_them(tmp_path, monkeypatch):
    def fake_fetch_all(session, api_key, route, params):
        p = dict(params)
        if p["frequency"] == "hourly":
            day = p["start"][:10]
            rows = [{"period": f"{day}T{h:02d}", "value": "1"} for h in range(24)]
        elif p["frequency"] == "daily":
            rows = [{"period": p["start"], "outage": "0"}]
        else:
            rows = [{"period": "2026-09", "plantid": "46"}]
        return rows, 1

    monkeypatch.setattr(extract_module, "fetch_all", fake_fetch_all)

    extract(date(2026, 12, 14), date(2026, 12, 14), tmp_path, "key")
    extract(date(2026, 12, 14), date(2026, 12, 14), tmp_path, "key")

    files = sorted(p.relative_to(tmp_path).as_posix() for p in tmp_path.rglob("*.json"))
    assert files == [
        "fuel_type_hourly/2026-12-14.json",
        "nuclear_generators_monthly/2026-09.json",
        "nuclear_outages_daily/2026-12-14.json",
        "region_hourly/2026-12-14.json",
    ]
    saved = json.loads((tmp_path / "fuel_type_hourly/2026-12-14.json").read_text())
    assert saved["row_count"] == 24
    assert not list(tmp_path.rglob("*.tmp"))