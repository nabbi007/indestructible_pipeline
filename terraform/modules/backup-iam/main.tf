# The IAM role AWS Backup assumes to read RDS and write/copy/restore recovery
# points.
#
# This lives in its own module on purpose: the KMS keys' policies reference this
# role ARN, and the backup vaults reference the KMS keys. Keeping the role
# separate from the vaults breaks what would otherwise be a module-level
# dependency cycle (kms -> role, vault -> kms). IAM is global, so no provider
# region matters here.

data "aws_iam_policy_document" "assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["backup.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "this" {
  name               = "${var.project}-backup-role"
  assume_role_policy = data.aws_iam_policy_document.assume.json
}

resource "aws_iam_role_policy_attachment" "backup" {
  role       = aws_iam_role.this.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForBackup"
}

resource "aws_iam_role_policy_attachment" "restore" {
  role       = aws_iam_role.this.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForRestores"
}
