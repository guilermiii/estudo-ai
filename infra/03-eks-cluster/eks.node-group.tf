resource "aws_eks_node_group" "critical_addon" {
  cluster_name    = aws_eks_cluster.this.name
  node_group_name = var.node_group.name
  node_role_arn   = aws_iam_role.node_group.arn
  subnet_ids      = local.private_subnet_ids
  ami_type        = var.node_group.ami_type
  capacity_type   = var.node_group.capacity_type
  disk_size       = var.node_group.disk_size
  instance_types  = var.node_group.instance_types
  labels          = var.node_group.labels

  scaling_config {
    desired_size = var.node_group.desired_size
    max_size     = var.node_group.max_size
    min_size     = var.node_group.min_size
  }

  update_config {
    max_unavailable = var.node_group.max_unavailable
  }

  tags = {
    Name = "${var.eks.name}-${var.node_group.name}"
  }

  depends_on = [
    aws_iam_role_policy_attachment.node_group_worker,
    aws_iam_role_policy_attachment.node_group_ecr_readonly,
    aws_iam_role_policy_attachment.node_group_ssm
  ]

  lifecycle {
    ignore_changes = [scaling_config[0].desired_size]
  }
}
