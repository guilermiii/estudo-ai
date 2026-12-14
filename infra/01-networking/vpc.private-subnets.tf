resource "aws_subnet" "private" {
  for_each = local.private_subnets

  vpc_id                  = aws_vpc.this.id
  cidr_block              = each.value.cidr_block
  availability_zone       = each.value.availability_zone
  map_public_ip_on_launch = false

  tags = {
    Name                                                = "${local.name_prefix}-private-${each.key}"
    "kubernetes.io/role/internal-elb"                   = "1"
    "kubernetes.io/cluster/${var.project.cluster_name}" = "shared"
    "karpenter.sh/discovery"                            = var.project.cluster_name
  }
}
