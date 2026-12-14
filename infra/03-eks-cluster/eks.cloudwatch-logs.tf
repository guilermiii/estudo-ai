resource "aws_cloudwatch_log_group" "cluster" {
  name              = "/aws/eks/${var.eks.name}/cluster"
  retention_in_days = var.eks.log_retention_days

  tags = {
    Name = "/aws/eks/${var.eks.name}/cluster"
  }
}
