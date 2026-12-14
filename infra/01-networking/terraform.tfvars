project = {
  name         = "eks-platform"
  environment  = "prod"
  region       = "us-east-1"
  cluster_name = "eks-platform-prod"
  tags = {
    Owner = "platform-team"
  }
}

vpc = {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  single_nat_gateway   = false
  availability_zones   = ["us-east-1a", "us-east-1b", "us-east-1c"]
  public_subnet_cidrs  = ["10.0.0.0/20", "10.0.16.0/20", "10.0.32.0/20"]
  private_subnet_cidrs = ["10.0.128.0/20", "10.0.144.0/20", "10.0.160.0/20"]
}
