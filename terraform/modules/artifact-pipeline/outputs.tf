output "ecr_repository_url" {
  value = aws_ecr_repository.app.repository_url
}

output "ecr_web_repository_url" {
  value = aws_ecr_repository.web.repository_url
}

output "github_connection_arn" {
  description = "Authorize this connection ONCE in the console before the first push."
  value       = aws_codestarconnections_connection.github.arn
}

output "pipeline_bucket_arn" {
  value = aws_s3_bucket.pipeline.arn
}

output "codedeploy_app" {
  value = aws_codedeploy_app.this.name
}

output "codedeploy_group" {
  value = aws_codedeploy_deployment_group.this.deployment_group_name
}

output "codeartifact_repo" {
  value = aws_codeartifact_repository.pypi.repository
}

output "pipeline_bucket" {
  value = aws_s3_bucket.pipeline.bucket
}

output "pipeline_name" {
  value = aws_codepipeline.this.name
}

output "codebuild_project" {
  value = aws_codebuild_project.app.name
}
