# The primary RDS PostgreSQL database — the "critical database" FinCorp must be
# able to restore in another region within 30 minutes.
#
# Lab settings: deletion_protection=false + skip_final_snapshot=true so the
# "simulate region failure" step can delete it cleanly. In production you'd set
# deletion_protection=true. The `Backup = <value>` tag is how AWS Backup finds it.

resource "random_password" "db" {
  length  = 24
  special = false # keep DSN-safe for the lab
}

resource "aws_ssm_parameter" "db_password" {
  name  = "/${var.project}/db/password"
  type  = "SecureString"
  value = random_password.db.result
}

resource "aws_db_instance" "this" {
  identifier     = "${var.project}-primary"
  engine         = "postgres"
  engine_version = var.db_engine_version
  instance_class = var.db_instance_class

  allocated_storage = var.db_allocated_storage
  storage_type      = "gp3"
  storage_encrypted = true
  kms_key_id        = var.kms_key_arn

  db_name  = var.db_name
  username = var.db_username
  password = random_password.db.result

  db_subnet_group_name    = var.db_subnet_group_name
  vpc_security_group_ids  = var.vpc_security_group_ids
  multi_az                = false
  publicly_accessible     = false
  backup_retention_period = 1

  deletion_protection = false
  skip_final_snapshot = true
  apply_immediately   = true

  tags = {
    Name   = "${var.project}-primary"
    Backup = var.backup_tag_value
  }
}
