provider "aws" {
  region = var.aws.region

  default_tags {
    tags = local.common_tags
  }
}

provider "kubernetes" {
  host                   = local.cluster_endpoint
  cluster_ca_certificate = base64decode(local.cluster_ca_data)

  exec {
    api_version = "client.authentication.k8s.io/v1beta1"
    command     = "aws"
    args        = ["eks", "get-token", "--cluster-name", local.cluster_name, "--region", var.aws.region]
    env = {
      AWS_ACCESS_KEY_ID     = local.eks_admin_access_key_id
      AWS_SECRET_ACCESS_KEY = local.eks_admin_secret_access_key
    }
  }
}

provider "helm" {
  kubernetes = {
    host                   = local.cluster_endpoint
    cluster_ca_certificate = base64decode(local.cluster_ca_data)
    exec = {
      api_version = "client.authentication.k8s.io/v1beta1"
      command     = "aws"
      args        = ["eks", "get-token", "--cluster-name", local.cluster_name, "--region", var.aws.region]
      env = {
        AWS_ACCESS_KEY_ID     = local.eks_admin_access_key_id
        AWS_SECRET_ACCESS_KEY = local.eks_admin_secret_access_key
      }
    }
  }
}

data "aws_caller_identity" "current" {}

data "aws_partition" "current" {}

data "terraform_remote_state" "networking" {
  backend = "s3"

  config = {
    bucket                      = var.remote_state.bucket
    key                         = var.remote_state.networking_key
    region                      = var.remote_state.region
    use_path_style              = true
    skip_credentials_validation = true
    skip_metadata_api_check     = true
    skip_region_validation      = true
    skip_requesting_account_id  = true
  }
}

data "terraform_remote_state" "security_edge" {
  backend = "s3"

  config = {
    bucket                      = var.remote_state.bucket
    key                         = var.remote_state.security_edge_key
    region                      = var.remote_state.region
    use_path_style              = true
    skip_credentials_validation = true
    skip_metadata_api_check     = true
    skip_region_validation      = true
    skip_requesting_account_id  = true
  }
}

data "terraform_remote_state" "eks_cluster" {
  backend = "s3"

  config = {
    bucket                      = var.remote_state.bucket
    key                         = var.remote_state.eks_cluster_key
    region                      = var.remote_state.region
    use_path_style              = true
    skip_credentials_validation = true
    skip_metadata_api_check     = true
    skip_region_validation      = true
    skip_requesting_account_id  = true
  }
}
