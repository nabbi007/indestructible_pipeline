variable "alias_name" {
  description = "KMS alias without the 'alias/' prefix (e.g. fincorp-primary)."
  type        = string
}

variable "description" {
  description = "Human description for the key."
  type        = string
}

variable "account_id" {
  description = "AWS account id (for the root key-policy statement)."
  type        = string
}

variable "backup_role_arn" {
  description = "ARN of the AWS Backup role that must be allowed to use this key for cross-region copy/restore."
  type        = string
}
