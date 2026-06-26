variable "project" {
  description = "Project name prefix."
  type        = string
}

variable "region" {
  description = "Region the pipeline runs in (for CodeBuild env vars)."
  type        = string
}

variable "account_id" {
  description = "AWS account id."
  type        = string
}

variable "github_repository" {
  description = "GitHub repo in 'owner/name' form that triggers the pipeline."
  type        = string
}

variable "github_branch" {
  description = "Branch whose pushes trigger a build + deploy."
  type        = string
  default     = "main"
}

variable "deploy_ec2_tag_value" {
  description = "Value of the Name tag on the EC2 instance(s) CodeDeploy targets."
  type        = string
}
