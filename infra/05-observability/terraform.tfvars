project = {
  name        = "eks-platform"
  environment = "prod"
  aws_region  = "us-east-1"
  owner       = "platform-engineering"
}

remote_state = {
  bucket          = "eks-devopsnanuvem-terraform-state"
  region          = "us-east-1"
  networking_key  = "eks-platform/01-networking/terraform.tfstate"
  eks_cluster_key = "eks-platform/03-eks-cluster/terraform.tfstate"
}

amp = {
  workspace_alias = "eks-platform-prod-amp"
  scraper_alias   = "eks-platform-prod-scraper"
  scrape_interval = "30s"
  scrape_timeout  = "10s"
}

amg = {
  workspace_name           = "eks-platform-prod-grafana"
  description              = "Amazon Managed Grafana workspace para observabilidade da plataforma EKS"
  grafana_version          = "12.4"
  account_access_type      = "CURRENT_ACCOUNT"
  authentication_providers = ["AWS_SSO"]
  permission_type          = "CUSTOMER_MANAGED"
  data_sources             = ["PROMETHEUS", "CLOUDWATCH"]
}
