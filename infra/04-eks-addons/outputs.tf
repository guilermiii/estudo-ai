output "vpc_cni_iam_role_arn" {
  description = "ARN da IAM Role IRSA do addon VPC CNI"
  value       = aws_iam_role.vpc_cni.arn
}

output "ebs_csi_iam_role_arn" {
  description = "ARN da IAM Role IRSA do addon AWS EBS CSI Driver"
  value       = aws_iam_role.ebs_csi.arn
}

output "cloudwatch_observability_iam_role_arn" {
  description = "ARN da IAM Role IRSA do addon Amazon CloudWatch Observability"
  value       = aws_iam_role.cloudwatch_observability.arn
}

output "aws_load_balancer_controller_iam_role_arn" {
  description = "ARN da IAM Role IRSA do AWS Load Balancer Controller"
  value       = aws_iam_role.aws_load_balancer_controller.arn
}

output "external_dns_iam_role_arn" {
  description = "ARN da IAM Role IRSA do External DNS"
  value       = aws_iam_role.external_dns.arn
}

output "karpenter_controller_iam_role_arn" {
  description = "ARN da IAM Role IRSA do Karpenter Controller"
  value       = aws_iam_role.karpenter_controller.arn
}

output "karpenter_node_iam_role_arn" {
  description = "ARN da IAM Role dos nós EC2 provisionados pelo Karpenter"
  value       = aws_iam_role.karpenter_node.arn
}

output "karpenter_node_iam_role_name" {
  description = "Nome da IAM Role dos nós EC2 provisionados pelo Karpenter"
  value       = aws_iam_role.karpenter_node.name
}

output "karpenter_interruption_sqs_queue_name" {
  description = "Nome da fila SQS de interrupções Spot/EC2 do Karpenter"
  value       = aws_sqs_queue.karpenter_interruption.name
}

output "karpenter_interruption_sqs_queue_arn" {
  description = "ARN da fila SQS de interrupções Spot/EC2 do Karpenter"
  value       = aws_sqs_queue.karpenter_interruption.arn
}
