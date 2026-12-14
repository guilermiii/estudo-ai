resource "aws_prometheus_scraper" "this" {
  count = var.amp.enabled ? 1 : 0

  alias = var.amp.scraper_alias

  source {
    eks {
      cluster_arn        = local.eks_cluster_arn
      subnet_ids         = local.private_subnet_ids
      security_group_ids = [local.eks_cluster_security_group_id]
    }
  }

  destination {
    amp {
      workspace_arn = aws_prometheus_workspace.this[0].arn
    }
  }

  scrape_configuration = yamlencode({
    global = {
      scrape_interval = var.amp.scrape_interval
      scrape_timeout  = var.amp.scrape_timeout
    }
    scrape_configs = [
      {
        job_name = "kubernetes-apiservers"
        kubernetes_sd_configs = [
          {
            role = "endpoints"
          }
        ]
        scheme = "https"
        tls_config = {
          ca_file              = "/var/run/secrets/kubernetes.io/serviceaccount/ca.crt"
          insecure_skip_verify = true
        }
        bearer_token_file = "/var/run/secrets/kubernetes.io/serviceaccount/token"
        relabel_configs = [
          {
            source_labels = [
              "__meta_kubernetes_namespace",
              "__meta_kubernetes_service_name",
              "__meta_kubernetes_endpoint_port_name"
            ]
            action = "keep"
            regex  = "default;kubernetes;https"
          }
        ]
      },
      {
        job_name = "cadvisor"
        scheme   = "https"
        tls_config = {
          ca_file              = "/var/run/secrets/kubernetes.io/serviceaccount/ca.crt"
          insecure_skip_verify = true
        }
        bearer_token_file = "/var/run/secrets/kubernetes.io/serviceaccount/token"
        kubernetes_sd_configs = [
          {
            role = "node"
          }
        ]
        relabel_configs = [
          {
            action = "labelmap"
            regex  = "__meta_kubernetes_node_label_(.+)"
          },
          {
            target_label = "__address__"
            replacement  = "kubernetes.default.svc:443"
          },
          {
            source_labels = ["__meta_kubernetes_node_name"]
            regex         = "(.+)"
            target_label  = "__metrics_path__"
            replacement   = "/api/v1/nodes/$1/proxy/metrics/cadvisor"
          }
        ]
      },
      {
        job_name = "prometheus-node-exporter"
        kubernetes_sd_configs = [
          {
            role = "endpoints"
          }
        ]
        relabel_configs = [
          {
            source_labels = ["__meta_kubernetes_endpoints_name"]
            action        = "keep"
            regex         = ".*node-exporter.*"
          },
          {
            source_labels = ["__meta_kubernetes_endpoint_node_name"]
            action        = "replace"
            target_label  = "node"
          },
          {
            source_labels = ["__meta_kubernetes_namespace"]
            action        = "replace"
            target_label  = "namespace"
          }
        ]
      }
    ]
  })

  tags = {
    Name = var.amp.scraper_alias
  }
}

resource "aws_eks_access_entry" "prometheus_scraper" {
  count = var.amp.enabled ? 1 : 0

  cluster_name  = local.eks_cluster_name
  principal_arn = aws_prometheus_scraper.this[0].role_arn
  type          = "STANDARD"

  tags = {
    Name = "${local.name_prefix}-amp-scraper-access"
  }
}

resource "aws_eks_access_policy_association" "prometheus_scraper" {
  count = var.amp.enabled ? 1 : 0

  cluster_name  = local.eks_cluster_name
  principal_arn = aws_prometheus_scraper.this[0].role_arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSAdminViewPolicy"

  access_scope {
    type = "cluster"
  }

  depends_on = [aws_eks_access_entry.prometheus_scraper]
}
