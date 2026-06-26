# Amazon ECR with the two lab-critical settings:
#   IMMUTABLE tags  -> a tag (the git SHA) can be pushed once, never overwritten.
#   scan_on_push    -> ECR scans every image on arrival (defence in depth behind
#                      the Trivy build gate).

resource "aws_ecr_repository" "app" {
  name                 = "${var.project}-service"
  image_tag_mutability = "IMMUTABLE"
  force_delete         = true # lab convenience: allow `terraform destroy` with images present

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "AES256"
  }
}

# Second repo for the dashboard (web) image — same immutability + scanning.
resource "aws_ecr_repository" "web" {
  name                 = "${var.project}-web"
  image_tag_mutability = "IMMUTABLE"
  force_delete         = true # lab convenience: allow `terraform destroy` with images present

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "AES256"
  }
}

resource "aws_ecr_lifecycle_policy" "app" {
  for_each   = toset([aws_ecr_repository.app.name, aws_ecr_repository.web.name])
  repository = each.key

  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Expire untagged images after 7 days"
        selection = {
          tagStatus   = "untagged"
          countType   = "sinceImagePushed"
          countUnit   = "days"
          countNumber = 7
        }
        action = { type = "expire" }
      }
    ]
  })
}
