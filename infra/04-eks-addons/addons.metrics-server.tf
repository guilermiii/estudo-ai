resource "aws_eks_addon" "metrics_server" {
  cluster_name                = local.cluster_name
  addon_name                  = "metrics-server"
  addon_version               = var.eks_addons.metrics_server.addon_version
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "PRESERVE"

  tags = {
    Name = "${local.cluster_name}-metrics-server"
  }
}
