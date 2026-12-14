# Nota: o catálogo EKS do Floci não inclui o add-on gerenciado "metrics-server",
# e o k3s embutido já provê o metrics-server em kube-system.
resource "helm_release" "metrics_server" {
  count = var.helm_charts.metrics_server.enabled ? 1 : 0

  name       = "metrics-server"
  repository = "https://kubernetes-sigs.github.io/metrics-server/"
  chart      = "metrics-server"
  version    = var.helm_charts.metrics_server.chart_version
  namespace  = var.helm_charts.metrics_server.namespace
  wait       = var.helm_charts.wait_for_ready

  depends_on = [aws_eks_addon.vpc_cni]
}
