project = {
  name        = "eks-platform"
  environment = "prod"
  region      = "us-east-1"
  tags = {
    Owner = "platform-team"
  }
}

dns = {
  domain_name               = "eks.devopsnanuvem.com"
  subject_alternative_names = ["*.eks.devopsnanuvem.com"]
  validation_record_ttl     = 60
}

wafv2 = {
  scope                      = "REGIONAL"
  rate_limit                 = 2000
  cloudwatch_metrics_enabled = true
  sampled_requests_enabled   = true
  log_retention_in_days      = 30
}
