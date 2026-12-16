# One identity per job, so each one only gets the access that job needs.
# Their OAuth secrets are created outside Terraform, which keeps them out of
# the state file.

resource "databricks_service_principal" "loader" {
  display_name     = "nuclear-loader-${var.environment}"
  workspace_access = true
}

resource "databricks_service_principal" "transformer" {
  display_name          = "nuclear-transformer-${var.environment}"
  databricks_sql_access = true
}

resource "databricks_service_principal" "reporter" {
  display_name          = "nuclear-reporter-${var.environment}"
  databricks_sql_access = true
}