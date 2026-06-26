# S3 bucket for CodePipeline's internal artifacts (source snapshot from GitHub +
# the build output that CodeDeploy pulls). Versioning is required by CodePipeline.

resource "aws_s3_bucket" "pipeline" {
  bucket        = "${var.project}-pipeline-${var.account_id}"
  force_destroy = true # lab convenience: lets `terraform destroy` empty it
}

resource "aws_s3_bucket_versioning" "pipeline" {
  bucket = aws_s3_bucket.pipeline.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "pipeline" {
  bucket                  = aws_s3_bucket.pipeline.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "pipeline" {
  bucket = aws_s3_bucket.pipeline.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
    }
  }
}
