# The bronze job's script, copied from jobs/ in this repo into the workspace.
# /Shared is readable by every workspace user, which includes the loader.
resource "databricks_workspace_file" "bronze_load" {
  source = "${path.module}/../../../jobs/bronze_load.py"
  path   = "/Shared/us-nuclear-grid-lakehouse/${var.environment}/bronze_load.py"
}

# Loads new landing files into the bronze tables. Runs as the loader, so it
# can only touch the landing volume and the bronze schema.
resource "databricks_job" "bronze_load" {
  name = "nuclear-bronze-load-${var.environment}"

  # Two runs at once could replace the same days in the same table.
  max_concurrent_runs = 1
  timeout_seconds     = 3600

  task {
    task_key        = "bronze_load"
    environment_key = "default"

    spark_python_task {
      python_file = databricks_workspace_file.bronze_load.workspace_path
      parameters  = ["--catalog", databricks_catalog.this.name]
    }
  }

  # Serverless environment 6: Python 3.12, the only compute Free Edition offers.
  environment {
    environment_key = "default"
    spec {
      environment_version = "6"
    }
  }

  run_as {
    service_principal_name = databricks_service_principal.loader.application_id
  }

  depends_on = [databricks_access_control_rule_set.loader]
}

# Airflow triggers this job with the loader's login, so the loader needs to
# see and run it. CAN_MANAGE_RUN allows starting and cancelling runs, but not
# changing the job itself, which stays with Terraform.
resource "databricks_permissions" "bronze_load" {
  job_id = databricks_job.bronze_load.id

  access_control {
    service_principal_name = databricks_service_principal.loader.application_id
    permission_level       = "CAN_MANAGE_RUN"
  }
}