data "aws_caller_identity" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id
}

# ---------------- Part 1: immutable artifact pipeline (primary region) --------
module "artifact_pipeline" {
  source               = "./modules/artifact-pipeline"
  project              = var.project
  region               = var.primary_region
  account_id           = local.account_id
  github_repository    = var.github_repository
  github_branch        = var.github_branch
  deploy_ec2_tag_value = "${var.project}-app" # must match the compute instance Name tag
}

# ---------------- Networking (one per region) --------------------------------
module "network_primary" {
  source        = "./modules/network"
  name          = "${var.project}-primary"
  vpc_cidr      = "10.0.0.0/16"
  enable_public = true # needs a public subnet for the EC2 compute instance
}

module "network_dr" {
  source    = "./modules/network"
  providers = { aws = aws.dr }
  name      = "${var.project}-dr"
  vpc_cidr  = "10.1.0.0/16"
}

# ---------------- DR plumbing: backup role + KMS keys -------------------------
module "backup_iam" {
  source  = "./modules/backup-iam"
  project = var.project
}

module "kms_primary" {
  source          = "./modules/kms"
  alias_name      = "${var.project}-primary"
  description     = "${var.project} primary-region key (RDS + backup vault)"
  account_id      = local.account_id
  backup_role_arn = module.backup_iam.role_arn
}

module "kms_dr" {
  source          = "./modules/kms"
  providers       = { aws = aws.dr }
  alias_name      = "${var.project}-dr"
  description     = "${var.project} DR-region key (copied backups + restored RDS)"
  account_id      = local.account_id
  backup_role_arn = module.backup_iam.role_arn
}

# ---------------- Part 2: primary database -----------------------------------
module "database" {
  source                 = "./modules/database"
  project                = var.project
  db_name                = var.db_name
  db_username            = var.db_username
  db_instance_class      = var.db_instance_class
  db_allocated_storage   = var.db_allocated_storage
  db_engine_version      = var.db_engine_version
  kms_key_arn            = module.kms_primary.key_arn
  db_subnet_group_name   = module.network_primary.db_subnet_group_name
  vpc_security_group_ids = [module.network_primary.security_group_id]
}

# ---------------- App runtime config (non-secret) in SSM ---------------------
# The CodeDeploy hook reads this to build the compose .env. Updating DB_HOST here
# (and redeploying) is how we repoint the app at the restored DB after a DR drill.
resource "aws_ssm_parameter" "app_env" {
  name = "/${var.project}/app/env"
  type = "String"
  value = join("\n", [
    "DB_HOST=${module.database.db_endpoint}",
    "DB_NAME=${var.db_name}",
    "DB_USER=${var.db_username}",
    "DEPLOY_REGION=${var.primary_region}",
  ])
}

# ---------------- Compute: EC2 that CodeDeploy deploys the stack to ----------
module "compute" {
  source                    = "./modules/compute-ec2"
  project                   = var.project
  region                    = var.primary_region
  vpc_id                    = module.network_primary.vpc_id
  public_subnet_id          = module.network_primary.public_subnet_id
  artifact_bucket_arn       = module.artifact_pipeline.pipeline_bucket_arn
  db_password_ssm_parameter = module.database.password_ssm_parameter
  app_env_ssm_parameter     = aws_ssm_parameter.app_env.name
}

# ---------------- Part 2: cross-region backup --------------------------------
module "backup" {
  source = "./modules/backup"
  providers = {
    aws    = aws
    aws.dr = aws.dr
  }
  project         = var.project
  backup_role_arn = module.backup_iam.role_arn
  kms_primary_arn = module.kms_primary.key_arn
  kms_dr_arn      = module.kms_dr.key_arn
  schedule_cron   = var.backup_schedule_cron
  retention_days  = var.backup_retention_days
}
