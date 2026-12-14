aws = {
  region = "us-east-1"
}

project = {
  name        = "eks-platform"
  environment = "prod"
  tags = {
    Owner  = "platform-engineering"
    Domain = "eks.devopsnanuvem.com"
  }
}

remote_state = {
  bucket            = "eks-platform-terraform-state"
  region            = "us-east-1"
  networking_key    = "01-networking/terraform.tfstate"
  security_edge_key = "02-security-edge/terraform.tfstate"
  eks_cluster_key   = "03-eks-cluster/terraform.tfstate"
}

eks_addons = {
  vpc_cni = {
    addon_version = "v1.23.2-eksbuild.1"
  }
  ebs_csi = {
    addon_version = "v1.66.0-eksbuild.1"
  }
  cloudwatch_observability = {
    addon_version = "v6.7.0-eksbuild.1"
  }
}

helm_charts = {
  wait_for_ready = false
  aws_load_balancer_controller = {
    chart_version = "1.11.0"
    namespace     = "kube-system"
    replicas      = 2
  }
  external_dns = {
    chart_version = "1.15.2"
    namespace     = "kube-system"
    domain_filter = "eks.devopsnanuvem.com"
    policy        = "sync"
  }
  karpenter = {
    chart_version             = "1.3.0"
    namespace                 = "kube-system"
    replicas                  = 2
    message_retention_seconds = 300
  }
  # Nota Floci: o k3s do EKS local já inclui o metrics-server embutido em kube-system.
  metrics_server = {
    enabled       = false
    chart_version = "3.12.2"
    namespace     = "kube-system"
  }
  prometheus_node_exporter = {
    chart_version = "4.44.0"
    namespace     = "monitoring"
  }
}
