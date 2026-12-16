locals {
  schemas = {
    bronze = "Raw EIA data, stored as it was received"
    silver = "Cleaned, typed and deduplicated data"
    gold   = "Facts, dimensions and aggregates used for reporting"
  }
}

# Created by bootstrap/create_catalogs.sql, then imported.
resource "databricks_catalog" "this" {
  name    = "nuclear_${var.environment}"
  comment = "US nuclear grid lakehouse, ${var.environment} environment"

  lifecycle {
    # Terraform cannot recreate a catalog on Default Storage, so never let it
    # destroy one. Databricks sets the storage path and the default properties,
    # not this code.
    prevent_destroy = true
    ignore_changes  = [storage_root, properties]
  }
}

resource "databricks_schema" "this" {
  for_each = local.schemas

  catalog_name = databricks_catalog.this.name
  name         = each.key
  comment      = each.value
}

# Airflow uploads the raw API responses here before the bronze job reads them.
resource "databricks_volume" "landing" {
  catalog_name = databricks_catalog.this.name
  schema_name  = databricks_schema.this["bronze"].name
  name         = "landing"
  volume_type  = "MANAGED"
  comment      = "Raw JSON files from the EIA API"
}