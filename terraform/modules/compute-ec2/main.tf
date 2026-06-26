# EC2 instance that RECEIVES CodeDeploy deployments and runs the docker-compose
# stack (web + api). Access via SSM Session Manager (no SSH, no port 22).
# The CodeDeploy hook pulls images from ECR and reads runtime config/secret from
# SSM at deploy time — nothing sensitive is baked into the image or this code.

data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

# ---- Security group: only the app port is open inbound ----
resource "aws_security_group" "app" {
  name        = "${var.project}-app-sg"
  description = "Inbound app traffic to the FinCorp service instance"
  vpc_id      = var.vpc_id

  ingress {
    description = "App HTTP"
    from_port   = var.app_port
    to_port     = var.app_port
    protocol    = "tcp"
    cidr_blocks = [var.allowed_ingress_cidr]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "${var.project}-app-sg" }
}

# ---- IAM: ECR pull, SSM (Session Manager + read config/secret), S3 revisions ----
data "aws_iam_policy_document" "assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "instance" {
  name               = "${var.project}-app-instance-role"
  assume_role_policy = data.aws_iam_policy_document.assume.json
}

resource "aws_iam_role_policy_attachment" "ecr" {
  role       = aws_iam_role.instance.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
}

resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.instance.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

data "aws_iam_policy_document" "instance" {
  # Read app config + DB password from SSM.
  statement {
    sid     = "ReadSsmConfig"
    actions = ["ssm:GetParameter", "ssm:GetParameters"]
    resources = [
      "arn:aws:ssm:${var.region}:*:parameter${var.db_password_ssm_parameter}",
      "arn:aws:ssm:${var.region}:*:parameter${var.app_env_ssm_parameter}",
    ]
  }
  statement {
    sid       = "DecryptSsm"
    actions   = ["kms:Decrypt"]
    resources = ["*"] # default aws/ssm key
  }
  # CodeDeploy agent downloads the deployment bundle from the artifact bucket.
  statement {
    sid       = "ReadRevisions"
    actions   = ["s3:GetObject", "s3:GetObjectVersion"]
    resources = ["${var.artifact_bucket_arn}/*"]
  }
}

resource "aws_iam_role_policy" "instance" {
  name   = "${var.project}-app-instance-policy"
  role   = aws_iam_role.instance.id
  policy = data.aws_iam_policy_document.instance.json
}

resource "aws_iam_instance_profile" "instance" {
  name = "${var.project}-app-instance-profile"
  role = aws_iam_role.instance.name
}

# ---- The instance ----
resource "aws_instance" "app" {
  ami                         = data.aws_ssm_parameter.al2023.value
  instance_type               = var.instance_type
  subnet_id                   = var.public_subnet_id
  vpc_security_group_ids      = [aws_security_group.app.id]
  iam_instance_profile        = aws_iam_instance_profile.instance.name
  associate_public_ip_address = true

  user_data                   = templatefile("${path.module}/user_data.sh.tftpl", { region = var.region })
  user_data_replace_on_change = true

  metadata_options {
    http_tokens   = "required" # IMDSv2 only
    http_endpoint = "enabled"
  }

  # CodeDeploy's deployment group targets this exact Name tag value.
  tags = { Name = "${var.project}-app" }
}
