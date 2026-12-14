resource "helm_release" "prometheus_node_exporter" {
  name             = "prometheus-node-exporter"
  repository       = "https://prometheus-community.github.io/helm-charts"
  chart            = "prometheus-node-exporter"
  version          = var.helm_charts.prometheus_node_exporter.chart_version
  namespace        = var.helm_charts.prometheus_node_exporter.namespace
  create_namespace = true
  wait             = var.helm_charts.wait_for_ready

  set = [
    {
      name  = "prometheus.monitor.enabled"
      value = "false"
    },
    {
      name  = "service.annotations.prometheus\\.io/scrape"
      value = "true"
      type  = "string"
    },
    {
      name  = "service.annotations.prometheus\\.io/port"
      value = "9100"
      type  = "string"
    }
  ]

  depends_on = [aws_eks_addon.vpc_cni]
}
