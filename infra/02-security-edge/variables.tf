variable "project" {
  description = "Configurações gerais do projeto, ambiente, região AWS e tags comuns"
  type = object({
    name        = string
    environment = string
    region      = string
    tags        = map(string)
  })
  nullable = false
}

variable "dns" {
  description = "Configurações da Hosted Zone no Route 53 e do certificado TLS no ACM"
  type = object({
    domain_name               = string
    subject_alternative_names = list(string)
    validation_record_ttl     = number
  })
  nullable = false
}

variable "wafv2" {
  description = "Configurações do AWS WAFv2 Regional Web ACL, rate limit e retenção de logs no CloudWatch"
  type = object({
    scope                      = string
    rate_limit                 = number
    cloudwatch_metrics_enabled = bool
    sampled_requests_enabled   = bool
    log_retention_in_days      = number
  })
  nullable = false
}
