resource "aws_route53_zone" "this" {
  name    = var.dns.domain_name
  comment = "Hosted Zone gerenciada via Terraform para ${var.dns.domain_name}"

  tags = {
    Name = "${local.name_prefix}-route53-zone"
  }
}
