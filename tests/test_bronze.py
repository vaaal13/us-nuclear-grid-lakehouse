import json
import os

import pytest
from delta import configure_spark_with_delta_pip
from pyspark.sql import SparkSession

from jobs.bronze_load import changed_files, load_dataset


@pytest.fixture(scope="module")
def spark(tmp_path_factory):
    builder = (
        SparkSession.builder.master("local[1]")
        .config("spark.sql.extensions", "io.delta.sql.DeltaSparkSessionExtension")
        .config("spark.sql.catalog.spark_catalog", "org.apache.spark.sql.delta.catalog.DeltaCatalog")
        .config("spark.sql.warehouse.dir", str(tmp_path_factory.mktemp("warehouse")))
        .config("spark.sql.shuffle.partitions", "1")
        .config("spark.ui.enabled", "false")
    )
    session = configure_spark_with_delta_pip(builder).getOrCreate()
    yield session
    session.stop()


def write_day(folder, day, values, mtime):
    rows = [
        {"period": f"{day}T{h:02d}", "respondent": "TVA", "respondent-name": "TVA", "value": v}
        for h, v in enumerate(values)
    ]
    path = folder / f"{day}.json"
    path.write_text(json.dumps({"partition": day, "fetched_at": "x", "rows": rows}))
    os.utime(path, (mtime, mtime))


def test_only_files_newer_than_the_lookback_are_picked(tmp_path):
    write_day(tmp_path, "2026-12-01", ["1"], mtime=1_000_000)
    write_day(tmp_path, "2026-12-02", ["1"], mtime=2_000_000)

    assert changed_files(str(tmp_path), None) == [
        str(tmp_path / "2026-12-01.json"),
        str(tmp_path / "2026-12-02.json"),
    ]
    assert changed_files(str(tmp_path), 2_000_000) == [str(tmp_path / "2026-12-02.json")]
    assert changed_files(str(tmp_path / "missing"), None) == []


def test_reloaded_days_are_replaced_not_duplicated(spark, tmp_path):
    table = "default.fuel_type_hourly"
    write_day(tmp_path, "2026-12-01", ["10", "11"], mtime=1_000_000)
    write_day(tmp_path, "2026-12-02", ["20", "21"], mtime=1_000_000)

    assert load_dataset(spark, str(tmp_path), table) == 2
    assert spark.table(table).count() == 4

    # Running again re-reads recent files, but the row count stays the same.
    load_dataset(spark, str(tmp_path), table)
    assert spark.table(table).count() == 4

    # EIA revised 2 Dec and now has three hours for it.
    write_day(tmp_path, "2026-12-02", ["20", "22", "23"], mtime=2_000_000)
    load_dataset(spark, str(tmp_path), table)

    result = {
        (r.partition, r.value) for r in spark.table(table).select("partition", "value").collect()
    }
    assert result == {
        ("2026-12-01", "10"),
        ("2026-12-01", "11"),
        ("2026-12-02", "20"),
        ("2026-12-02", "22"),
        ("2026-12-02", "23"),
    }
    assert "respondent_name" in spark.table(table).columns