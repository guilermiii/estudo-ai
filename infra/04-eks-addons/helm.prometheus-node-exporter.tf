resource "helm_release" "prometheus_node_exporter" {
  name             = "prometheus-node-exporter"
  repository       = "https://prometheus-community.github.io/helm-charts"
  chart            = "prometheus-node-exporter"
  version          = var.helm_charts.prometheus_node_exporter.chart_version
  namespace        = var.helm_charts.prometheus_node_exporter.namespace
  create_namespace = true

  set = [
    {
      name  = "prometheus.monitor.enabled"
      value = "false"
    },
    {
      name  = "service.annotations.prometheus\\.io/scrape"
      value = "true"
    },
    {
      name  = "service.annotations.prometheus\\.io/port"
      value = "9100"
    }
  ]

  depends_on = [aws_eks_addon.vpc_cni]
}
