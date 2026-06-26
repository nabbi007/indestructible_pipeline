# Vault in the primary region.
resource "aws_backup_vault" "primary" {
  name        = "${var.project}-primary-vault"
  kms_key_arn = var.kms_primary_arn
}

# Vault in the DR region (note the provider).
resource "aws_backup_vault" "dr" {
  provider    = aws.dr
  name        = "${var.project}-dr-vault"
  kms_key_arn = var.kms_dr_arn
}

resource "aws_backup_plan" "this" {
  name = "${var.project}-daily-cross-region"

  rule {
    rule_name         = "daily-with-dr-copy"
    target_vault_name = aws_backup_vault.primary.name
    schedule          = var.schedule_cron
    start_window      = 60
    completion_window = 180

    lifecycle {
      delete_after = var.retention_days
    }

    # THE KEY PART: copy each recovery point to the DR region's vault.
    copy_action {
      destination_vault_arn = aws_backup_vault.dr.arn
      lifecycle {
        delete_after = var.retention_days
      }
    }
  }
}

resource "aws_backup_selection" "rds" {
  name         = "${var.project}-rds-selection"
  plan_id      = aws_backup_plan.this.id
  iam_role_arn = var.backup_role_arn

  selection_tag {
    type  = "STRINGEQUALS"
    key   = var.selection_tag_key
    value = var.selection_tag_value
  }
}
