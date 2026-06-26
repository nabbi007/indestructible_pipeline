variable "project" {
  description = "Project name prefix."
  type        = string
}

variable "region" {
  description = "Region the instance runs in (primary)."
  type        = string
}

variable "vpc_id" {
  description = "VPC to launch into."
  type        = string
}

variable "public_subnet_id" {
  description = "Public subnet for the instance."
  type        = string
}

variable "instance_type" {
  description = "EC2 instance size. t3.micro is free-tier eligible."
  type        = string
  default     = "t3.micro"
}

variable "app_port" {
  description = "Port exposed to the internet (nginx/web container listens here)."
  type        = number
  default     = 80
}

variable "allowed_ingress_cidr" {
  description = "CIDR allowed to reach the app. Default open for the lab demo."
  type        = string
  default     = "0.0.0.0/0"
}

# --- For the instance IAM role (so CodeDeploy hooks can pull config/images) ---
variable "artifact_bucket_arn" {
  description = "CodePipeline artifact bucket ARN (CodeDeploy agent downloads revisions from here)."
  type        = string
}

variable "db_password_ssm_parameter" {
  description = "SSM SecureString name holding the DB password (read by the deploy hook)."
  type        = string
}

variable "app_env_ssm_parameter" {
  description = "SSM parameter name holding non-secret app runtime config."
  type        = string
}
