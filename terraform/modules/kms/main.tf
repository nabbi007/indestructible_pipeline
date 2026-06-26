# A single customer-managed KMS key + alias, region-agnostic.
#
# Why customer-managed (not the default aws/rds key)? AWS Backup CANNOT copy a
# snapshot encrypted with a default AWS-managed key across regions. So each region
# gets its own CMK, and the key policy grants the AWS Backup role permission to
# use it for encrypt/decrypt/copy/restore.

data "aws_iam_policy_document" "this" {
  statement {
    sid       = "RootFullAccess"
    actions   = ["kms:*"]
    resources = ["*"]
    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${var.account_id}:root"]
    }
  }

  statement {
    sid = "AllowBackupRole"
    actions = [
      "kms:Encrypt", "kms:Decrypt", "kms:ReEncrypt*",
      "kms:GenerateDataKey*", "kms:DescribeKey", "kms:CreateGrant",
    ]
    resources = ["*"]
    principals {
      type        = "AWS"
      identifiers = [var.backup_role_arn]
    }
  }
}

resource "aws_kms_key" "this" {
  description             = var.description
  deletion_window_in_days = 7
  enable_key_rotation     = true
  policy                  = data.aws_iam_policy_document.this.json
}

resource "aws_kms_alias" "this" {
  name          = "alias/${var.alias_name}"
  target_key_id = aws_kms_key.this.key_id
}
