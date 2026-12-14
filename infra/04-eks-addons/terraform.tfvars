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
  bucket            = "devopsnanuvem-eks-terraform-state"
  region            = "us-east-1"
  networking_key    = "eks-platform/01-networking/terraform.tfstate"
  security_edge_key = "eks-platform/02-security-edge/terraform.tfstate"
  eks_cluster_key   = "eks-platform/03-eks-cluster/terraform.tfstate"
}

eks_addons = {
  vpc_cni = {
    addon_version = "v1.19.2-eksbuild.1"
  }
  metrics_server = {
    addon_version = "v0.7.2-eksbuild.2"
  }
  ebs_csi = {
    addon_version = "v1.38.1-eksbuild.1"
  }
  cloudwatch_observability = {
    addon_version = "v3.1.0-eksbuild.1"
  }
}

helm_charts = {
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
  prometheus_node_exporter = {
    chart_version = "4.44.0"
    namespace     = "monitoring"
  }
}
