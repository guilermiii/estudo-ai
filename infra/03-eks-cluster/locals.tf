locals {
  common_tags = merge(
    {
      Project     = var.project.name
      Environment = var.project.environment
      ManagedBy   = "terraform"
      Stack       = "03-eks-cluster"
    },
    var.project.tags
  )

  vpc_id             = data.terraform_remote_state.networking.outputs.vpc_id
  private_subnet_ids = data.terraform_remote_state.networking.outputs.private_subnet_ids
  partition          = data.aws_partition.current.partition
}
