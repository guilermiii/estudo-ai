output "prometheus_workspace_id" {
  description = "ID do workspace Amazon Managed Service for Prometheus (AMP)"
  value       = aws_prometheus_workspace.this.id
}

output "prometheus_workspace_arn" {
  description = "ARN do workspace Amazon Managed Service for Prometheus (AMP)"
  value       = aws_prometheus_workspace.this.arn
}

output "prometheus_workspace_endpoint" {
  description = "Endpoint do workspace Amazon Managed Service for Prometheus (AMP)"
  value       = aws_prometheus_workspace.this.prometheus_endpoint
}

output "prometheus_scraper_id" {
  description = "ID do Managed Scraper do Amazon Managed Service for Prometheus"
  value       = aws_prometheus_scraper.this.id
}

output "grafana_workspace_id" {
  description = "ID do workspace Amazon Managed Grafana (AMG)"
  value       = aws_grafana_workspace.this.id
}

output "grafana_workspace_endpoint" {
  description = "Endpoint do workspace Amazon Managed Grafana (AMG)"
  value       = aws_grafana_workspace.this.endpoint
}
