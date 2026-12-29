# Uses the login saved by the Databricks CLI, so no credentials live in code.
provider "databricks" {
  profile = "nuclear"
}

import {
  to = module.environment.databricks_catalog.this
  id = "nuclear_dev"
}

module "environment" {
  source = "../../modules/environment"

  environment = "dev"
  account_id  = "62f893f4-df5a-431b-860c-d6e976c967e6"

  # Pull requests are built and tested in dev, never in prod.
  create_ci_identity = true
}