# GitHub Actions logs in as this identity to build each pull request in its
# own schemas (ci_pr_<number>_silver and _gold). It can read bronze and create
# schemas, which it then owns and drops when the PR closes. It can't touch the
# real silver and gold. Only dev has one, so CI never reaches prod data.
resource "databricks_service_principal" "ci" {
  count = var.create_ci_identity ? 1 : 0

  display_name          = "nuclear-ci-${var.environment}"
  databricks_sql_access = true
}