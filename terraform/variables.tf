variable "project" {
  description = "Short name prefixed onto every resource."
  type        = string
  default     = "fincorp"
}

variable "primary_region" {
  description = "Primary region where the app, pipeline and live RDS run."
  type        = string
  default     = "eu-west-1"
}

variable "dr_region" {
  description = "Disaster-recovery region. Backups are copied here and the DB is restored here."
  type        = string
  default     = "eu-central-1"
}

# ---- CI/CD source ----
variable "github_repository" {
  description = "GitHub repo (owner/name) whose pushes trigger build + deploy."
  type        = string
  default     = "nabbi007/indestructible_pipeline"
}

variable "github_branch" {
  description = "Branch that triggers an automatic deploy."
  type        = string
  default     = "main"
}

# ---- Database ----
variable "db_name" {
  description = "Initial database name."
  type        = string
  default     = "fincorp"
}

variable "db_username" {
  description = "RDS master username."
  type        = string
  default     = "fincorp_admin"
}

variable "db_instance_class" {
  description = "RDS instance size. db.t3.micro keeps lab cost minimal."
  type        = string
  default     = "db.t3.micro"
}

variable "db_allocated_storage" {
  description = "RDS storage in GiB."
  type        = number
  default     = 20
}

variable "db_engine_version" {
  description = "Postgres engine version."
  type        = string
  default     = "16.10"
}

# ---- Backup ----
variable "backup_schedule_cron" {
  description = "AWS Backup daily schedule (cron, UTC). Default: 05:00 UTC daily."
  type        = string
  default     = "cron(0 5 * * ? *)"
}

variable "backup_retention_days" {
  description = "Days to keep backups in BOTH the primary and DR vaults."
  type        = number
  default     = 7
}
