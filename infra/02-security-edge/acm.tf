resource "aws_acm_certificate" "this" {
  domain_name               = var.dns.domain_name
  subject_alternative_names = var.dns.subject_alternative_names
  validation_method         = "DNS"

  tags = {
    Name = "${local.name_prefix}-acm-certificate"
  }

  lifecycle {
    create_before_destroy = true
  }
}
