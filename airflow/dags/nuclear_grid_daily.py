"""Daily pipeline: EIA API -> landing volume -> bronze (PySpark job) -> silver and gold (dbt).

Each run reloads the 7 days up to its date, because EIA revises recent data.
Missed days (the Mac was off) are caught up one run at a time, oldest first.
"""

import os
from datetime import UTC, datetime, timedelta

from airflow.providers.databricks.operators.databricks import DatabricksRunNowOperator
from airflow.providers.standard.operators.bash import BashOperator
from airflow.sdk import dag

ENV = os.environ.get("PIPELINE_ENV", "dev")
PROJECT = "/opt/airflow/project"
PYTHON = "/opt/airflow/project-venv/bin/python"

DEFAULT_ARGS = {
    # EIA and Databricks errors are usually temporary, so retry with growing
    # waits (5, 10, 20 min) before failing the run.
    "retries": 3,
    "retry_delay": timedelta(minutes=5),
    "retry_exponential_backoff": True,
    "max_retry_delay": timedelta(minutes=30),
    "execution_timeout": timedelta(minutes=45),
}


@dag(
    dag_id="nuclear_grid_daily",
    description=__doc__.splitlines()[0],
    # 12:00 UTC, after EIA publishes the previous day's outage report.
    schedule="0 12 * * *",
    start_date=datetime(2026, 12, 20, tzinfo=UTC),
    catchup=True,
    # One run at a time: catch-up runs and the bronze job must not overlap.
    max_active_runs=1,
    dagrun_timeout=timedelta(hours=3),
    default_args=DEFAULT_ARGS,
    tags=["eia", "databricks", "dbt", ENV],
)
def nuclear_grid_daily():
    extract = BashOperator(
        task_id="extract",
        bash_command=(
            f"cd {PROJECT} && {PYTHON} -m ingestion.extract "
            "--start {{ macros.ds_add(ds, -6) }} --end {{ ds }}"
        ),
    )

    # Only the files this run wrote. The 10 minutes of slack covers a retry
    # that starts after the files were written, and clock drift.
    upload = BashOperator(
        task_id="upload",
        bash_command=(
            f"cd {PROJECT} && {PYTHON} -m ingestion.upload --env {ENV} "
            "--modified-since {{ (dag_run.start_date - macros.timedelta(minutes=10)).isoformat() }}"
        ),
    )

    # Runs the Terraform-managed job, which runs as the loader. Deferrable: the
    # triggerer waits on Databricks, so no worker slot sits idle meanwhile.
    bronze = DatabricksRunNowOperator(
        task_id="bronze_load",
        databricks_conn_id="databricks_loader",
        job_name=f"nuclear-bronze-load-{ENV}",
        deferrable=True,
        polling_period_seconds=30,
    )

    # Fails the run if bronze didn't actually get new data, before any model is built.
    freshness = BashOperator(
        task_id="dbt_source_freshness",
        bash_command=f"cd {PROJECT}/dbt && dbt source freshness --target {ENV}",
    )

    dbt_build = BashOperator(
        task_id="dbt_build",
        bash_command=f"cd {PROJECT}/dbt && dbt build --target {ENV}",
        # A failed test is a data problem, not a glitch: retrying won't fix it.
        retries=1,
    )

    extract >> upload >> bronze >> freshness >> dbt_build


nuclear_grid_daily()