resource "aws_wafv2_web_acl" "this" {
  name        = "${local.name_prefix}-waf-acl"
  description = "Regional WAFv2 Web ACL para proteção de borda dos ALBs do cluster EKS"
  scope       = var.wafv2.scope

  default_action {
    allow {}
  }

  rule {
    name     = "aws-managed-ip-reputation"
    priority = 10

    override_action {
      none {}
    }

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesAmazonIpReputationList"
        vendor_name = "AWS"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = var.wafv2.cloudwatch_metrics_enabled
      metric_name                = "${local.name_prefix}-waf-ip-reputation"
      sampled_requests_enabled   = var.wafv2.sampled_requests_enabled
    }
  }

  rule {
    name     = "aws-managed-common-rules"
    priority = 20

    override_action {
      none {}
    }

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesCommonRuleSet"
        vendor_name = "AWS"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = var.wafv2.cloudwatch_metrics_enabled
      metric_name                = "${local.name_prefix}-waf-common-rules"
      sampled_requests_enabled   = var.wafv2.sampled_requests_enabled
    }
  }

  rule {
    name     = "aws-managed-known-bad-inputs"
    priority = 30

    override_action {
      none {}
    }

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesKnownBadInputsRuleSet"
        vendor_name = "AWS"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = var.wafv2.cloudwatch_metrics_enabled
      metric_name                = "${local.name_prefix}-waf-known-bad-inputs"
      sampled_requests_enabled   = var.wafv2.sampled_requests_enabled
    }
  }

  rule {
    name     = "aws-managed-sqli-rules"
    priority = 40

    override_action {
      none {}
    }

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesSQLiRuleSet"
        vendor_name = "AWS"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = var.wafv2.cloudwatch_metrics_enabled
      metric_name                = "${local.name_prefix}-waf-sqli-rules"
      sampled_requests_enabled   = var.wafv2.sampled_requests_enabled
    }
  }

  rule {
    name     = "rate-limit-by-ip"
    priority = 50

    action {
      block {}
    }

    statement {
      rate_based_statement {
        limit              = var.wafv2.rate_limit
        aggregate_key_type = "IP"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = var.wafv2.cloudwatch_metrics_enabled
      metric_name                = "${local.name_prefix}-waf-rate-limit"
      sampled_requests_enabled   = var.wafv2.sampled_requests_enabled
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = var.wafv2.cloudwatch_metrics_enabled
    metric_name                = "${local.name_prefix}-waf-acl"
    sampled_requests_enabled   = var.wafv2.sampled_requests_enabled
  }

  tags = {
    Name = "${local.name_prefix}-waf-acl"
  }
}

resource "aws_cloudwatch_log_group" "waf" {
  name              = "aws-waf-logs-${local.name_prefix}-waf-acl"
  retention_in_days = var.wafv2.log_retention_in_days

  tags = {
    Name = "aws-waf-logs-${local.name_prefix}-waf-acl"
  }
}

resource "aws_wafv2_web_acl_logging_configuration" "this" {
  log_destination_configs = [aws_cloudwatch_log_group.waf.arn]
  resource_arn            = aws_wafv2_web_acl.this.arn
}
