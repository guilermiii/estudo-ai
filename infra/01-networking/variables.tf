variable "project" {
  description = "Configurações gerais do projeto, ambiente, região AWS, nome do cluster EKS e tags comuns"
  type = object({
    name         = string
    environment  = string
    region       = string
    cluster_name = string
    tags         = map(string)
  })
  nullable = false
}

variable "vpc" {
  description = "Configurações da VPC, subnets públicas e privadas Multi-AZ e estratégia de NAT Gateway"
  type = object({
    cidr_block           = string
    enable_dns_support   = bool
    enable_dns_hostnames = bool
    single_nat_gateway   = bool
    availability_zones   = list(string)
    public_subnet_cidrs  = list(string)
    private_subnet_cidrs = list(string)
  })
  nullable = false
}
