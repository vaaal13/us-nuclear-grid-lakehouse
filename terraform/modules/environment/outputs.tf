output "bronze_job_id" {
  description = "ID of the bronze load job, used to run it from the CLI and Airflow."
  value       = databricks_job.bronze_load.id
}

output "ci_service_principal_id" {
  description = "Numeric ID of the CI service principal, used to create its OAuth secret. Null without one."
  value       = one(databricks_service_principal.ci[*].id)
}

output "ci_application_id" {
  description = "Application (client) ID GitHub Actions logs in with. Null without a CI identity."
  value       = one(databricks_service_principal.ci[*].application_id)
}