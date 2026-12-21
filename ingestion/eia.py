"""Small client for the EIA API v2, with paging and retries."""

import time

import requests
from requests.adapters import HTTPAdapter
from urllib3.util.retry import Retry

BASE_URL = "https://api.eia.gov/v2"
PAGE_SIZE = 5000  # the most rows the API returns in one JSON response
PAUSE_SECONDS = 0.5  # EIA asks clients to stay well under 5 requests a second


class IncompleteDownload(Exception):
    """The API returned fewer rows than it said it had."""


def make_session() -> requests.Session:
    """A session that retries rate limits, server errors and dropped connections."""
    retry = Retry(
        total=5,
        backoff_factor=2,  # waits 2, 4, 8, 16 seconds between attempts
        status_forcelist=[429, 500, 502, 503, 504],
        allowed_methods=["GET"],
        respect_retry_after_header=True,
        retry_after_max=60,  # EIA can ask for hours; fail and let Airflow retry later
        raise_on_status=False,  # hand back the last response, so we raise our own error
    )
    session = requests.Session()
    session.mount("https://", HTTPAdapter(max_retries=retry))
    return session


def fetch_all(
    session: requests.Session,
    api_key: str,
    route: str,
    params: list[tuple[str, str]],
) -> tuple[list[dict], int]:
    """Download every row for a query, one page at a time.

    Returns the rows and the number of pages it took.
    """
    rows: list[dict] = []
    pages = 0
    while True:
        page_params = [
            ("api_key", api_key),
            *params,
            ("offset", str(len(rows))),
            ("length", str(PAGE_SIZE)),
        ]
        try:
            response = session.get(f"{BASE_URL}/{route}/data/", params=page_params, timeout=60)
        except requests.RequestException as error:
            # The default message includes the URL, which contains the API key.
            raise requests.ConnectionError(
                f"Could not reach EIA for {route}: {type(error).__name__}"
            ) from None
        if response.status_code >= 400:
            # Raise without the URL, because it contains the API key.
            raise requests.HTTPError(
                f"EIA returned HTTP {response.status_code} for {route}: {response.text[:300]}"
            )
        body = response.json()["response"]
        total = int(body["total"])
        page = body["data"]
        rows.extend(page)
        pages += 1

        if len(rows) >= total or not page:
            break
        time.sleep(PAUSE_SECONDS)

    if len(rows) != total:
        raise IncompleteDownload(f"{route}: expected {total} rows, got {len(rows)}")
    return rows, pages