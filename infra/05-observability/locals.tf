data "terraform_remote_state" "networking" {
  backend = "s3"

  config = {
    bucket = var.remote_state.bucket
    key    = var.remote_state.networking_key
    region = var.remote_state.region
  }
}

data "terraform_remote_state" "eks_cluster" {
  backend = "s3"

  config = {
    bucket = var.remote_state.bucket
    key    = var.remote_state.eks_cluster_key
    region = var.remote_state.region
  }
}

locals {
  name_prefix = "${var.project.name}-${var.project.environment}"

  private_subnet_ids            = data.terraform_remote_state.networking.outputs.private_subnet_ids
  eks_cluster_name              = data.terraform_remote_state.eks_cluster.outputs.eks_cluster_name
  eks_cluster_arn               = data.terraform_remote_state.eks_cluster.outputs.eks_cluster_arn
  eks_cluster_security_group_id = data.terraform_remote_state.eks_cluster.outputs.eks_cluster_security_group_id

  common_tags = {
    Project     = var.project.name
    Environment = var.project.environment
    Owner       = var.project.owner
    Stack       = "05-observability"
    ManagedBy   = "terraform"
  }
}
