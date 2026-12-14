resource "aws_prometheus_workspace" "this" {
  count = var.amp.enabled ? 1 : 0

  alias = var.amp.workspace_alias

  tags = {
    Name = var.amp.workspace_alias
  }
}
