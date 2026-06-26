# Optional public networking (created only when enable_public = true).
#
# This gives the VPC an internet gateway and one public subnet so an EC2
# instance can pull its image from ECR and serve HTTP to the world. The private
# subnets above are unaffected — the database stays private.

resource "aws_internet_gateway" "this" {
  count  = var.enable_public ? 1 : 0
  vpc_id = aws_vpc.this.id
  tags   = { Name = "${var.name}-igw" }
}

resource "aws_subnet" "public" {
  count                   = var.enable_public ? 1 : 0
  vpc_id                  = aws_vpc.this.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, 10)
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true
  tags                    = { Name = "${var.name}-public-subnet" }
}

resource "aws_route_table" "public" {
  count  = var.enable_public ? 1 : 0
  vpc_id = aws_vpc.this.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.this[0].id
  }
  tags = { Name = "${var.name}-public-rt" }
}

resource "aws_route_table_association" "public" {
  count          = var.enable_public ? 1 : 0
  subnet_id      = aws_subnet.public[0].id
  route_table_id = aws_route_table.public[0].id
}
