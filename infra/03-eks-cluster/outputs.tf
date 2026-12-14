output "eks_cluster_name" {
  description = "Nome do cluster Amazon EKS"
  value       = aws_eks_cluster.this.name
}

output "eks_cluster_arn" {
  description = "ARN do cluster Amazon EKS"
  value       = aws_eks_cluster.this.arn
}

output "eks_cluster_endpoint" {
  description = "Endpoint da API Kubernetes do cluster Amazon EKS"
  value       = aws_eks_cluster.this.endpoint
}

output "eks_cluster_certificate_authority_data" {
  description = "Certificado CA (base64) do cluster Amazon EKS"
  value       = aws_eks_cluster.this.certificate_authority[0].data
}

output "eks_cluster_security_group_id" {
  description = "ID do security group gerenciado do cluster Amazon EKS"
  value       = aws_eks_cluster.this.vpc_config[0].cluster_security_group_id
}

output "oidc_provider_arn" {
  description = "ARN do provedor IAM OIDC associado ao cluster EKS para IRSA"
  value       = aws_iam_openid_connect_provider.this.arn
}

output "oidc_provider_url" {
  description = "URL do issuer OIDC do cluster EKS"
  value       = aws_iam_openid_connect_provider.this.url
}

output "ecr_repository_urls" {
  description = "Mapa de URLs dos repositórios Amazon ECR provisionados para workloads"
  value       = { for key, repo in aws_ecr_repository.this : key => repo.repository_url }
}

output "eks_admin_access_key_id" {
  description = "Access Key ID do usuário IAM administrativo para autenticação via aws eks get-token"
  value       = aws_iam_access_key.eks_admin.id
}

output "eks_admin_secret_access_key" {
  description = "Secret Access Key do usuário IAM administrativo para autenticação via aws eks get-token"
  value       = aws_iam_access_key.eks_admin.secret
  sensitive   = true
}
