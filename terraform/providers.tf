provider "aws" {
  region = var.primary_region

  default_tags {
    tags = {
      Project   = var.project
      ManagedBy = "terraform"
      Lab       = "immutable-indestructible-pipeline"
    }
  }
}

provider "aws" {
  alias  = "dr"
  region = var.dr_region

  default_tags {
    tags = {
      Project   = var.project
      ManagedBy = "terraform"
      Lab       = "immutable-indestructible-pipeline"
    }
  }
}
