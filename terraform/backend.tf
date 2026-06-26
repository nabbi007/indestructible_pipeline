terraform {
  backend "s3" {
    bucket       = "fincorp-tfstate-259401054581"
    key          = "indestructible-pipeline/terraform.tfstate"
    region       = "eu-west-1"
    encrypt      = true
    use_lockfile = true
  }
}
