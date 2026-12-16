-- Run once in the Databricks SQL editor before the first terraform apply.
-- Free Edition uses Default Storage, and the API that Terraform calls cannot
-- create a catalog there. Terraform imports these catalogs and manages
-- everything inside them.

CREATE CATALOG nuclear_dev;

CREATE CATALOG nuclear_prod;