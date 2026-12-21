from datetime import date

import pytest
import requests

from ingestion.datasets import DATASETS
from ingestion.eia import IncompleteDownload, fetch_all


class FakeResponse:
    def __init__(self, body, status_code=200):
        self.body = body
        self.status_code = status_code
        self.text = str(body)

    def json(self):
        return self.body


class FakeSession:
    """Serves a fixed list of rows, honouring offset and length."""

    def __init__(self, rows, total=None):
        self.rows = rows
        self.total = len(rows) if total is None else total
        self.calls = 0

    def get(self, url, params, timeout):
        self.calls += 1
        p = dict(params)
        offset, length = int(p["offset"]), int(p["length"])
        page = self.rows[offset : offset + length]
        return FakeResponse({"response": {"total": str(self.total), "data": page}})


def test_fetch_all_reads_every_page(monkeypatch):
    monkeypatch.setattr("ingestion.eia.PAUSE_SECONDS", 0)
    rows = [{"n": i} for i in range(12_001)]
    session = FakeSession(rows)

    result, pages = fetch_all(session, "key", "route", [])

    assert result == rows
    assert pages == 3
    assert session.calls == 3


def test_fetch_all_fails_when_rows_are_missing(monkeypatch):
    monkeypatch.setattr("ingestion.eia.PAUSE_SECONDS", 0)
    session = FakeSession([{"n": 1}], total=2)

    with pytest.raises(IncompleteDownload):
        fetch_all(session, "key", "route", [])


def test_hourly_params_cover_the_whole_day():
    day = date(2026, 12, 14)
    params = dict(DATASETS["fuel_type_hourly"].params(day, day))

    assert params["start"] == "2026-12-14T00"
    assert params["end"] == "2026-12-14T23"


def test_regional_totals_are_never_requested():
    day = date(2026, 12, 14)
    params = DATASETS["fuel_type_hourly"].params(day, day)
    respondents = {v for k, v in params if k == "facets[respondent][]"}

    assert not respondents & {"US48", "CAL", "CAR", "MIDW", "TEX"}


def test_errors_never_include_the_api_key(monkeypatch):
    class BrokenSession:
        def get(self, url, params, timeout):
            raise requests.ConnectionError(f"failed: {url}?api_key=secret-key")

    with pytest.raises(requests.ConnectionError) as error:
        fetch_all(BrokenSession(), "secret-key", "route", [])

    assert "secret-key" not in str(error.value)