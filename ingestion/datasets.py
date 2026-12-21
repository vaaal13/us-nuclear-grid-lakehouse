"""The EIA datasets this project downloads, one request definition each."""

from dataclasses import dataclass
from datetime import date

# Grid operators (balancing authorities) with at least one nuclear reactor.
# Regional totals such as US48 or MIDW are left out, because they would
# count the same power twice.
NUCLEAR_GRID_OPERATORS = [
    "BPAT", "CISO", "CPLE", "DUK", "ERCO", "FPL", "ISNE", "MISO",
    "NYIS", "PJM", "SCEG", "SOCO", "SRP", "SWPP", "TVA",
]


@dataclass(frozen=True)
class Dataset:
    name: str
    route: str
    frequency: str  # hourly, daily or monthly
    columns: list[str]
    facets: dict[str, list[str]]
    sort: list[str]
    # Monthly data is published about three months late and then revised,
    # so every run refreshes at least this many recent days of it.
    min_reload_days: int = 0

    def params(self, start: date, end: date) -> list[tuple[str, str]]:
        """Query parameters from start to end, both days included."""
        if self.frequency == "hourly":
            first, last = f"{start}T00", f"{end}T23"
        elif self.frequency == "daily":
            first, last = start.isoformat(), end.isoformat()
        else:
            first, last = start.strftime("%Y-%m"), end.strftime("%Y-%m")

        params = [("frequency", self.frequency), ("start", first), ("end", last)]
        params += [(f"data[{i}]", col) for i, col in enumerate(self.columns)]
        for facet, values in self.facets.items():
            params += [(f"facets[{facet}][]", v) for v in values]
        # A fixed sort order keeps pages stable while paging with offset.
        for i, col in enumerate(self.sort):
            params += [(f"sort[{i}][column]", col), (f"sort[{i}][direction]", "asc")]
        return params

    def partition(self, row: dict) -> str:
        """The file a row is saved in: its UTC day, or its month for monthly data."""
        return row["period"][:7] if self.frequency == "monthly" else row["period"][:10]


DATASETS = {
    d.name: d
    for d in [
        # Hourly generation by fuel type, per grid operator.
        Dataset(
            name="fuel_type_hourly",
            route="electricity/rto/fuel-type-data",
            frequency="hourly",
            columns=["value"],
            facets={"respondent": NUCLEAR_GRID_OPERATORS},
            sort=["period", "respondent", "fueltype"],
        ),
        # Hourly demand, generation and net imports, per grid operator.
        Dataset(
            name="region_hourly",
            route="electricity/rto/region-data",
            frequency="hourly",
            columns=["value"],
            facets={"respondent": NUCLEAR_GRID_OPERATORS, "type": ["D", "NG", "TI"]},
            sort=["period", "respondent", "type"],
        ),
        # Daily outage for every US nuclear reactor.
        Dataset(
            name="nuclear_outages_daily",
            route="nuclear-outages/generator-nuclear-outages",
            frequency="daily",
            columns=["capacity", "outage", "percentOutage"],
            facets={},
            sort=["period", "facility", "generator"],
        ),
        # Monthly inventory of nuclear generators. It gives each reactor's
        # grid operator, which links outages to the grid data.
        Dataset(
            name="nuclear_generators_monthly",
            route="electricity/operating-generator-capacity",
            frequency="monthly",
            columns=["nameplate-capacity-mw", "net-summer-capacity-mw"],
            facets={"energy_source_code": ["NUC"]},
            sort=["period", "plantid", "generatorid"],
            min_reload_days=180,
        ),
    ]
}