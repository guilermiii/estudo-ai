output "route53_zone_id" {
  description = "ID da Hosted Zone criada no Route 53"
  value       = aws_route53_zone.this.zone_id
}

output "route53_zone_name_servers" {
  description = "Lista de servidores DNS (NS) da Hosted Zone para delegação na zona pai"
  value       = aws_route53_zone.this.name_servers
}

output "acm_certificate_arn" {
  description = "ARN do certificado TLS emitido pelo AWS Certificate Manager"
  value       = aws_acm_certificate.this.arn
}

output "wafv2_web_acl_arn" {
  description = "ARN do Regional Web ACL no AWS WAFv2 para associação aos ALBs"
  value       = aws_wafv2_web_acl.this.arn
}
