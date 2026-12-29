# Power BI in the browser can only log in to Databricks on AWS with a personal
# access token, so the prod reporter needs permission to create one. The token
# can only do what the reporter can: read nuclear_prod.gold.
#
# This setting covers the whole workspace, and dev and prod share one
# workspace, so only prod manages it. Admins keep their access regardless.
resource "databricks_permissions" "tokens" {
  authorization = "tokens"

  access_control {
    service_principal_name = module.environment.reporter_application_id
    permission_level       = "CAN_USE"
  }
}