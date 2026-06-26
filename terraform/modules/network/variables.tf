variable "name" {
  description = "Name prefix for resources (e.g. fincorp-primary / fincorp-dr)."
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block for this region's VPC."
  type        = string
}

variable "enable_public" {
  description = "If true, also create an internet gateway + one public subnet (needed to run public-facing EC2 compute). The DR region leaves this off."
  type        = bool
  default     = false
}
