resource "aws_prometheus_workspace" "this" {
  alias = var.amp.workspace_alias

  tags = {
    Name = var.amp.workspace_alias
  }
}
