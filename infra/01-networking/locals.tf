locals {
  name_prefix = "${var.project.name}-${var.project.environment}"

  common_tags = merge(
    {
      Project     = var.project.name
      Environment = var.project.environment
      ManagedBy   = "Terraform"
      Stack       = "01-networking"
    },
    var.project.tags
  )

  public_subnets = {
    for idx, az in var.vpc.availability_zones : az => {
      cidr_block        = var.vpc.public_subnet_cidrs[idx]
      availability_zone = az
    }
  }

  private_subnets = {
    for idx, az in var.vpc.availability_zones : az => {
      cidr_block        = var.vpc.private_subnet_cidrs[idx]
      availability_zone = az
    }
  }

  nat_gateway_azs = var.vpc.single_nat_gateway ? toset([var.vpc.availability_zones[0]]) : toset(var.vpc.availability_zones)
}
