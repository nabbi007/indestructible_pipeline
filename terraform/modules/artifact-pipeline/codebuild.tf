# CodeBuild project that runs buildspec.yml. Privileged mode is required to run
# `docker build` inside the build container.

resource "aws_cloudwatch_log_group" "codebuild" {
  name              = "/codebuild/${var.project}-build"
  retention_in_days = 14
}

resource "aws_codebuild_project" "app" {
  name         = "${var.project}-build"
  description  = "Builds, scans (Trivy gate) and pushes the immutable FinCorp image."
  service_role = aws_iam_role.codebuild.arn

  artifacts {
    type = "CODEPIPELINE"
  }

  environment {
    compute_type    = "BUILD_GENERAL1_SMALL"
    image           = "aws/codebuild/amazonlinux2-x86_64-standard:5.0"
    type            = "LINUX_CONTAINER"
    privileged_mode = true

    environment_variable {
      name  = "AWS_ACCOUNT_ID"
      value = var.account_id
    }
    environment_variable {
      name  = "AWS_DEFAULT_REGION"
      value = var.region
    }
    environment_variable {
      name  = "ECR_REPO_URI"
      value = aws_ecr_repository.app.repository_url
    }
    environment_variable {
      name  = "ECR_REPO_NAME"
      value = aws_ecr_repository.app.name
    }
    environment_variable {
      name  = "ECR_WEB_REPO_URI"
      value = aws_ecr_repository.web.repository_url
    }
    environment_variable {
      name  = "CODEARTIFACT_DOMAIN"
      value = aws_codeartifact_domain.this.domain
    }
    environment_variable {
      name  = "CODEARTIFACT_DOMAIN_OWNER"
      value = var.account_id
    }
    environment_variable {
      name  = "CODEARTIFACT_REPO"
      value = aws_codeartifact_repository.pypi.repository
    }
  }

  source {
    type      = "CODEPIPELINE"
    buildspec = "buildspec.yml"
  }

  logs_config {
    cloudwatch_logs {
      group_name = aws_cloudwatch_log_group.codebuild.name
    }
  }
}
