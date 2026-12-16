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
}