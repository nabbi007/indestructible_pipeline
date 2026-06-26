# This module creates resources in TWO regions, so it requires two provider
# configurations: the default `aws` (primary) for the plan/selection/primary
# vault, and `aws.dr` for the DR vault. The root must pass both via `providers`.

terraform {
  required_providers {
    aws = {
      source                = "hashicorp/aws"
      configuration_aliases = [aws.dr]
    }
  }
}
