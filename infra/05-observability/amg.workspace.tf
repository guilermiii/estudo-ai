resource "aws_grafana_workspace" "this" {
  count = var.amg.enabled ? 1 : 0

  name                     = var.amg.workspace_name
  description              = var.amg.description
  account_access_type      = var.amg.account_access_type
  authentication_providers = var.amg.authentication_providers
  permission_type          = var.amg.permission_type
  grafana_version          = var.amg.grafana_version
  role_arn                 = aws_iam_role.grafana.arn
  data_sources             = var.amg.data_sources

  tags = {
    Name = var.amg.workspace_name
  }

  depends_on = [
    aws_iam_role_policy.grafana_amp,
    aws_iam_role_policy.grafana_cloudwatch
  ]
}
