"""Load the raw EIA JSON files from the landing volume into bronze Delta tables.

Runs as a Databricks job (see terraform/modules/environment/jobs.tf):
    bronze_load.py --catalog nuclear_dev

Each JSON file holds one day (or one month) of one dataset. A run loads only
the files that changed since the last run, and replaces those days in the
table, so running it twice never duplicates rows.
"""

import argparse
import os

from pyspark.sql import DataFrame, SparkSession
from pyspark.sql import functions as F

DATASETS = [
    "fuel_type_hourly",
    "region_hourly",
    "nuclear_outages_daily",
    "nuclear_generators_monthly",
]

# Files changed up to this long before the newest loaded file are read again.
# Reloading a day is harmless, so this only guards against clock differences.
LOOKBACK_SECONDS = 600


def changed_files(folder: str, loaded_up_to: float | None) -> list[str]:
    """JSON files in folder modified after loaded_up_to (seconds since 1970)."""
    if not os.path.isdir(folder):
        return []
    cutoff = None if loaded_up_to is None else loaded_up_to - LOOKBACK_SECONDS
    return sorted(
        entry.path
        for entry in os.scandir(folder)
        if entry.name.endswith(".json")
        and (cutoff is None or entry.stat().st_mtime > cutoff)
    )


def loaded_up_to(spark: SparkSession, table: str) -> float | None:
    """Modification time of the newest file already in the table, or None."""
    if not spark.catalog.tableExists(table):
        return None
    return spark.table(table).agg(F.max(F.unix_timestamp("_file_modified_at"))).first()[0]


def to_rows(raw: DataFrame) -> DataFrame:
    """One output row per API row, kept as text, plus where and when it came from."""
    rows = raw.select(
        "partition",
        "fetched_at",
        F.col("_metadata.file_path").alias("_source_file"),
        F.col("_metadata.file_modification_time").alias("_file_modified_at"),
        F.explode("rows").alias("row"),
    ).select("row.*", "partition", "fetched_at", "_source_file", "_file_modified_at")
    # EIA names like "respondent-name" need backticks in SQL, so use underscores.
    renamed = [F.col(f"`{c}`").alias(c.replace("-", "_")) for c in rows.columns]
    return rows.select(*renamed).withColumn("_loaded_at", F.current_timestamp())


def load_dataset(spark: SparkSession, landing: str, table: str) -> int:
    files = changed_files(landing, loaded_up_to(spark, table))
    if not files:
        print(f"{table}: no new files")
        return 0

    rows = to_rows(spark.read.option("multiLine", True).json(files))
    partitions = sorted(r.partition for r in rows.select("partition").distinct().collect())
    in_list = ", ".join(f"'{p}'" for p in partitions)

    # Replace only the days in this batch; every other day is left alone.
    (
        rows.write.format("delta")
        .mode("overwrite")
        .option("replaceWhere", f"partition IN ({in_list})")
        .option("mergeSchema", "true")
        .saveAsTable(table)
    )
    print(f"{table}: {len(files)} files, {len(partitions)} partitions replaced")
    return len(files)


def main() -> None:
    parser = argparse.ArgumentParser(description="Load landing files into bronze tables")
    parser.add_argument("--catalog", required=True)
    args = parser.parse_args()

    spark = SparkSession.builder.getOrCreate()
    for dataset in DATASETS:
        load_dataset(
            spark,
            landing=f"/Volumes/{args.catalog}/bronze/landing/{dataset}",
            table=f"{args.catalog}.bronze.{dataset}",
        )


if __name__ == "__main__":
    main()