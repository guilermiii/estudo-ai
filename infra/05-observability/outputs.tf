output "prometheus_workspace_id" {
  description = "ID do workspace Amazon Managed Service for Prometheus (AMP)"
  value       = try(aws_prometheus_workspace.this[0].id, null)
}

output "prometheus_workspace_arn" {
  description = "ARN do workspace Amazon Managed Service for Prometheus (AMP)"
  value       = try(aws_prometheus_workspace.this[0].arn, null)
}

output "prometheus_workspace_endpoint" {
  description = "Endpoint do workspace Amazon Managed Service for Prometheus (AMP)"
  value       = try(aws_prometheus_workspace.this[0].prometheus_endpoint, null)
}

output "prometheus_scraper_id" {
  description = "ID do Managed Scraper do Amazon Managed Service for Prometheus"
  value       = try(aws_prometheus_scraper.this[0].id, null)
}

output "grafana_workspace_id" {
  description = "ID do workspace Amazon Managed Grafana (AMG)"
  value       = try(aws_grafana_workspace.this[0].id, null)
}

output "grafana_workspace_endpoint" {
  description = "Endpoint do workspace Amazon Managed Grafana (AMG)"
  value       = try(aws_grafana_workspace.this[0].endpoint, null)
}
