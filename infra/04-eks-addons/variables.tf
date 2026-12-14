variable "aws" {
  description = "Configurações do provider AWS"
  type = object({
    region = string
  })
  nullable = false
}

variable "project" {
  description = "Metadados globais do projeto e tags padrão"
  type = object({
    name        = string
    environment = string
    tags        = map(string)
  })
  nullable = false
}

variable "remote_state" {
  description = "Configuração do remote state S3 para leitura dos outputs das stacks anteriores"
  type = object({
    bucket            = string
    region            = string
    networking_key    = string
    security_edge_key = string
    eks_cluster_key   = string
  })
  nullable = false
}

variable "eks_addons" {
  description = "Configurações dos Amazon EKS Managed Add-ons"
  type = object({
    vpc_cni = object({
      addon_version = string
    })
    ebs_csi = object({
      addon_version = string
    })
    cloudwatch_observability = object({
      addon_version = string
    })
  })
  nullable = false
}

variable "helm_charts" {
  description = "Configurações dos Helm charts gerenciados no cluster EKS"
  type = object({
    wait_for_ready = bool
    aws_load_balancer_controller = object({
      chart_version = string
      namespace     = string
      replicas      = number
    })
    external_dns = object({
      chart_version = string
      namespace     = string
      domain_filter = string
      policy        = string
    })
    karpenter = object({
      chart_version             = string
      namespace                 = string
      replicas                  = number
      message_retention_seconds = number
    })
    metrics_server = object({
      enabled       = bool
      chart_version = string
      namespace     = string
    })
    prometheus_node_exporter = object({
      chart_version = string
      namespace     = string
    })
  })
  nullable = false
}
