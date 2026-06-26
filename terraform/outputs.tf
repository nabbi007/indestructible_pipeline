# Root outputs — these are the single source of truth the scripts/ read from.
# (Names kept stable so scripts don't need to change.)

output "primary_region" {
  description = "Primary region (app, pipeline, live RDS)."
  value       = var.primary_region
}

output "dr_region" {
  description = "Disaster-recovery region."
  value       = var.dr_region
}

# ---- Artifact pipeline ----
output "ecr_repository_url" {
  value = module.artifact_pipeline.ecr_repository_url
}

output "ecr_web_repository_url" {
  value = module.artifact_pipeline.ecr_web_repository_url
}

output "github_connection_arn" {
  description = "Authorize this ONCE in the console (Developer Tools → Connections) before the first push."
  value       = module.artifact_pipeline.github_connection_arn
}

output "codeartifact_repo" {
  value = module.artifact_pipeline.codeartifact_repo
}

output "pipeline_bucket" {
  description = "CodePipeline artifact bucket."
  value       = module.artifact_pipeline.pipeline_bucket
}

output "pipeline_name" {
  value = module.artifact_pipeline.pipeline_name
}

output "codebuild_project" {
  value = module.artifact_pipeline.codebuild_project
}

# ---- Compute (running app) ----
output "app_url" {
  description = "Public URL of the running FinCorp service."
  value       = module.compute.app_url
}

output "app_instance_id" {
  description = "EC2 instance id (for SSM redeploy)."
  value       = module.compute.instance_id
}

# ---- Database ----
output "primary_db_identifier" {
  value = module.database.db_identifier
}

output "primary_db_arn" {
  value = module.database.db_arn
}

output "db_password_ssm_parameter" {
  value = module.database.password_ssm_parameter
}

output "primary_db_endpoint" {
  description = "Primary RDS endpoint address (for app redeploy)."
  value       = module.database.db_endpoint
}

output "db_name" {
  value = var.db_name
}

output "app_env_ssm_parameter" {
  description = "SSM parameter holding non-secret app runtime config."
  value       = aws_ssm_parameter.app_env.name
}

output "db_username" {
  value = var.db_username
}

# ---- Backup / DR ----
output "primary_backup_vault" {
  value = module.backup.primary_vault_name
}

output "dr_backup_vault" {
  value = module.backup.dr_vault_name
}

output "backup_role_arn" {
  value = module.backup_iam.role_arn
}

output "dr_db_subnet_group" {
  description = "DB subnet group in the DR region to restore into."
  value       = module.network_dr.db_subnet_group_name
}

output "dr_db_security_group_id" {
  value = module.network_dr.security_group_id
}

output "dr_kms_key_arn" {
  description = "DR-region KMS key for the restored database."
  value       = module.kms_dr.key_arn
}
