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
  bucket         = "devopsnanuvem-eks-terraform-state"
  region         = "us-east-1"
  networking_key = "eks-platform/01-networking/terraform.tfstate"
}

eks = {
  name                                        = "eks-platform-prod"
  version                                     = "1.36"
  authentication_mode                         = "API_AND_CONFIG_MAP"
  bootstrap_cluster_creator_admin_permissions = true
  endpoint_private_access                     = true
  endpoint_public_access                      = true
  public_access_cidrs                         = ["0.0.0.0/0"]
  enabled_log_types                           = ["api", "audit", "authenticator", "controllerManager", "scheduler"]
  log_retention_days                          = 30
}

node_group = {
  name            = "critical-addons"
  ami_type        = "AL2023_x86_64_STANDARD"
  capacity_type   = "ON_DEMAND"
  disk_size       = 50
  instance_types  = ["m6i.large", "m6a.large"]
  desired_size    = 2
  min_size        = 2
  max_size        = 4
  max_unavailable = 1
  labels = {
    "node-role.kubernetes.io/critical-addons" = "true"
  }
}

access_entries = {
  platform_admin = {
    principal_arn           = "arn:aws:iam::123456789012:role/platform-admin"
    type                    = "STANDARD"
    policy_arn              = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
    access_scope_type       = "cluster"
    access_scope_namespaces = []
  }
}

ecr_repositories = {
  site_portifolio = {
    name                 = "site-portifolio"
    image_tag_mutability = "IMMUTABLE"
    scan_on_push         = true
    force_delete         = false
    max_image_count      = 10
  }
}
