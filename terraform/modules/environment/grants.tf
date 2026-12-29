# databricks_grants owns the full list of grants on each object. Access added
# by hand shows up in the next plan and is removed by the next apply.

locals {
  loader      = databricks_service_principal.loader.application_id
  transformer = databricks_service_principal.transformer.application_id
  reporter    = databricks_service_principal.reporter.application_id
  # Empty when this environment has no CI identity.
  ci = databricks_service_principal.ci[*].application_id

  read_schema  = ["USE_SCHEMA", "SELECT"]
  build_schema = ["USE_SCHEMA", "CREATE_TABLE", "SELECT", "MODIFY"]
}

resource "databricks_grants" "catalog" {
  catalog = databricks_catalog.this.name

  grant {
    principal  = local.loader
    privileges = ["USE_CATALOG"]
  }

  grant {
    principal  = local.transformer
    privileges = ["USE_CATALOG"]
  }

  grant {
    principal  = local.reporter
    privileges = ["USE_CATALOG"]
  }

  # CI creates its own per-PR schemas in this catalog.
  dynamic "grant" {
    for_each = local.ci
    content {
      principal  = grant.value
      privileges = ["USE_CATALOG", "CREATE_SCHEMA"]
    }
  }
}

resource "databricks_grants" "landing" {
  volume = databricks_volume.landing.id

  grant {
    principal  = local.loader
    privileges = ["READ_VOLUME", "WRITE_VOLUME"]
  }
}

resource "databricks_grants" "bronze" {
  schema = databricks_schema.this["bronze"].id

  grant {
    principal  = local.loader
    privileges = local.build_schema
  }

  grant {
    principal  = local.transformer
    privileges = local.read_schema
  }

  dynamic "grant" {
    for_each = local.ci
    content {
      principal  = grant.value
      privileges = local.read_schema
    }
  }
}

resource "databricks_grants" "silver" {
  schema = databricks_schema.this["silver"].id

  grant {
    principal  = local.transformer
    privileges = local.build_schema
  }
}

resource "databricks_grants" "gold" {
  schema = databricks_schema.this["gold"].id

  grant {
    principal  = local.transformer
    privileges = local.build_schema
  }

  grant {
    principal  = local.reporter
    privileges = local.read_schema
  }
}