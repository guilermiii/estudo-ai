locals {
  common_tags = merge(
    {
      Project     = var.project.name
      Environment = var.project.environment
      ManagedBy   = "terraform"
      Stack       = "04-eks-addons"
    },
    var.project.tags
  )

  account_id = data.aws_caller_identity.current.account_id
  partition  = data.aws_partition.current.partition

  vpc_id          = data.terraform_remote_state.networking.outputs.vpc_id
  route53_zone_id = data.terraform_remote_state.security_edge.outputs.route53_zone_id

  cluster_name                = data.terraform_remote_state.eks_cluster.outputs.eks_cluster_name
  cluster_arn                 = data.terraform_remote_state.eks_cluster.outputs.eks_cluster_arn
  cluster_endpoint            = data.terraform_remote_state.eks_cluster.outputs.eks_cluster_endpoint
  cluster_ca_data             = data.terraform_remote_state.eks_cluster.outputs.eks_cluster_certificate_authority_data
  oidc_provider_arn           = data.terraform_remote_state.eks_cluster.outputs.oidc_provider_arn
  oidc_provider_url           = data.terraform_remote_state.eks_cluster.outputs.oidc_provider_url
  oidc_issuer_host            = replace(local.oidc_provider_url, "https://", "")
  eks_admin_access_key_id     = data.terraform_remote_state.eks_cluster.outputs.eks_admin_access_key_id
  eks_admin_secret_access_key = data.terraform_remote_state.eks_cluster.outputs.eks_admin_secret_access_key

  karpenter_interruption_events = {
    scheduled_change = {
      name        = "scheduled-change"
      description = "Captura eventos AWS Health Scheduled Change para drenagem graciosa pelo Karpenter"
      event_pattern = jsonencode({
        source      = ["aws.health"]
        detail-type = ["AWS Health Event"]
      })
    }
    spot_interruption = {
      name        = "spot-interruption"
      description = "Captura avisos de interrupção de instâncias EC2 Spot para o Karpenter"
      event_pattern = jsonencode({
        source      = ["aws.ec2"]
        detail-type = ["EC2 Spot Instance Interruption Warning"]
      })
    }
    rebalance_recommendation = {
      name        = "rebalance-recommendation"
      description = "Captura recomendações de rebalanceamento EC2 para o Karpenter"
      event_pattern = jsonencode({
        source      = ["aws.ec2"]
        detail-type = ["EC2 Instance Rebalance Recommendation"]
      })
    }
    instance_state_change = {
      name        = "instance-state-change"
      description = "Captura mudanças de estado de instâncias EC2 para o Karpenter"
      event_pattern = jsonencode({
        source      = ["aws.ec2"]
        detail-type = ["EC2 Instance State-change Notification"]
      })
    }
  }
}
