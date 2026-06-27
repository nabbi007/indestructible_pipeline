variable "project" {
  description = "Project name prefix."
  type        = string
}

variable "db_name" {
  type    = string
  default = "fincorp"
}

variable "db_username" {
  type    = string
  default = "fincorp_admin"
}

variable "db_instance_class" {
  type    = string
  default = "db.t3.micro"
}

variable "db_allocated_storage" {
  type    = number
  default = 20
}

variable "db_engine_version" {
  type    = string
  default = "16.10"
}

variable "kms_key_arn" {
  description = "Customer-managed KMS key used to encrypt the DB (so backups can be copied cross-region)."
  type        = string
}

variable "db_subnet_group_name" {
  description = "DB subnet group to launch into."
  type        = string
}

variable "vpc_security_group_ids" {
  description = "Security groups for the DB."
  type        = list(string)
}

variable "backup_tag_value" {
  description = "Value for the 'Backup' tag that the AWS Backup selection matches."
  type        = string
  default     = "daily"
}
