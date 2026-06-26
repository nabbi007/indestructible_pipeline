# Minimal private networking for an RDS database in one region.
#
# This module is region-agnostic: the root calls it once per region, passing the
# appropriate provider. RDS needs a DB subnet group spanning >= 2 AZs, so we
# create two private subnets, a subnet group, and a security group allowing
# Postgres from within the VPC.

data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_vpc" "this" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = { Name = "${var.name}-vpc" }
}

resource "aws_subnet" "this" {
  count             = 2
  vpc_id            = aws_vpc.this.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 8, count.index)
  availability_zone = data.aws_availability_zones.available.names[count.index]
  tags              = { Name = "${var.name}-subnet-${count.index}" }
}

resource "aws_db_subnet_group" "this" {
  name       = "${var.name}-db-subnets"
  subnet_ids = aws_subnet.this[*].id
}

resource "aws_security_group" "db" {
  name        = "${var.name}-db-sg"
  description = "Postgres access within the VPC"
  vpc_id      = aws_vpc.this.id

  ingress {
    description = "Postgres from within the VPC"
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
