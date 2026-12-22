# Uses the login saved by the Databricks CLI, so no credentials live in code.
provider "databricks" {
  profile = "nuclear"
}

import {
  to = module.environment.databricks_catalog.this
  id = "nuclear_prod"
}

module "environment" {
  source = "../../modules/environment"

  environment = "prod"
  account_id  = "62f893f4-df5a-431b-860c-d6e976c967e6"
}