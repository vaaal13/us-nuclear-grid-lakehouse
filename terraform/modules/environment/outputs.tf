output "bronze_job_id" {
  description = "ID of the bronze load job, used to run it from the CLI and Airflow."
  value       = databricks_job.bronze_load.id
}