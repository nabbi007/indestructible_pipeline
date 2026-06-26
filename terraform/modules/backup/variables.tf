variable "project" {
  description = "Project name prefix."
  type        = string
}

variable "backup_role_arn" {
  description = "AWS Backup service role ARN."
  type        = string
}

variable "kms_primary_arn" {
  description = "KMS key for the primary-region vault."
  type        = string
}

variable "kms_dr_arn" {
  description = "KMS key for the DR-region vault."
  type        = string
}

variable "schedule_cron" {
  description = "Daily backup schedule (cron, UTC)."
  type        = string
  default     = "cron(0 5 * * ? *)"
}

variable "retention_days" {
  description = "Days to keep recovery points in both vaults."
  type        = number
  default     = 7
}

variable "selection_tag_key" {
  type    = string
  default = "Backup"
}

variable "selection_tag_value" {
  type    = string
  default = "daily"
}
