data "databricks_current_user" "me" {}

# A job may only run as a service principal if whoever deploys it holds the
# servicePrincipal.user role on it. This rule set is authoritative, so it
# also keeps the manager role the deployer already has.
resource "databricks_access_control_rule_set" "loader" {
  name = "accounts/${var.account_id}/servicePrincipals/${databricks_service_principal.loader.application_id}/ruleSets/default"

  grant_rules {
    principals = ["users/${data.databricks_current_user.me.user_name}"]
    role       = "roles/servicePrincipal.manager"
  }

  grant_rules {
    principals = ["users/${data.databricks_current_user.me.user_name}"]
    role       = "roles/servicePrincipal.user"
  }
}