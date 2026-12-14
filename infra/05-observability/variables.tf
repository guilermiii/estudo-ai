variable "project" {
  description = "Metadados gerais do projeto e região AWS alvo"
  type = object({
    name        = string
    environment = string
    aws_region  = string
    owner       = string
  })
  nullable = false
}

variable "remote_state" {
  description = "Configurações do backend S3 para consumo de outputs das stacks dependentes (01-networking e 03-eks-cluster)"
  type = object({
    bucket          = string
    region          = string
    networking_key  = string
    eks_cluster_key = string
  })
  nullable = false
}

variable "amp" {
  description = "Configurações do Amazon Managed Service for Prometheus (AMP) e Managed Scraper"
  type = object({
    enabled         = bool
    workspace_alias = string
    scraper_alias   = string
    scrape_interval = string
    scrape_timeout  = string
  })
  nullable = false
}

variable "amg" {
  description = "Configurações do workspace Amazon Managed Grafana (AMG)"
  type = object({
    enabled                  = bool
    workspace_name           = string
    description              = string
    grafana_version          = string
    account_access_type      = string
    authentication_providers = list(string)
    permission_type          = string
    data_sources             = list(string)
  })
  nullable = false
}
