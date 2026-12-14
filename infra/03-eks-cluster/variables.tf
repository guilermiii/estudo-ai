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
  description = "Configuração do remote state S3 para leitura dos outputs da stack de rede"
  type = object({
    bucket         = string
    region         = string
    networking_key = string
  })
  nullable = false
}

variable "eks" {
  description = "Configurações do cluster Amazon EKS, acesso de rede e logs do control plane"
  type = object({
    name                                        = string
    version                                     = string
    authentication_mode                         = string
    bootstrap_cluster_creator_admin_permissions = bool
    endpoint_private_access                     = bool
    endpoint_public_access                      = bool
    public_access_cidrs                         = list(string)
    enabled_log_types                           = list(string)
    log_retention_days                          = number
  })
  nullable = false
}

variable "node_group" {
  description = "Configurações do Managed Node Group dedicado a addons críticos do cluster"
  type = object({
    name            = string
    ami_type        = string
    capacity_type   = string
    disk_size       = number
    instance_types  = list(string)
    desired_size    = number
    min_size        = number
    max_size        = number
    max_unavailable = number
    labels          = map(string)
  })
  nullable = false
}

variable "access_entries" {
  description = "Mapa de EKS Access Entries e associações de políticas de acesso ao cluster"
  type = map(object({
    principal_arn           = string
    type                    = string
    policy_arn              = string
    access_scope_type       = string
    access_scope_namespaces = list(string)
  }))
  nullable = false
}

variable "ecr_repositories" {
  description = "Mapa de repositórios Amazon ECR para imagens de workloads implantados no cluster"
  type = map(object({
    name                 = string
    image_tag_mutability = string
    scan_on_push         = bool
    force_delete         = bool
    max_image_count      = number
  }))
  nullable = false
}
