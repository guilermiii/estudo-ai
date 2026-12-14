resource "aws_subnet" "public" {
  for_each = local.public_subnets

  vpc_id                  = aws_vpc.this.id
  cidr_block              = each.value.cidr_block
  availability_zone       = each.value.availability_zone
  map_public_ip_on_launch = false

  tags = {
    Name                                                = "${local.name_prefix}-public-${each.key}"
    "kubernetes.io/role/elb"                            = "1"
    "kubernetes.io/cluster/${var.project.cluster_name}" = "shared"
  }
}
