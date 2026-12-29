variable "environment" {
  description = "Environment name. Used in comments and resource names."
  type        = string

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment must be dev or prod."
  }
}

variable "account_id" {
  description = "Databricks account ID. Not a secret; access rules for service principals are named after it."
  type        = string
}

variable "create_ci_identity" {
  description = "Create the CI service principal that builds each pull request in its own schemas. Dev only."
  type        = bool
  default     = false
}