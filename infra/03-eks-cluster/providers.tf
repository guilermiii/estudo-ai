provider "aws" {
  region = var.aws.region

  default_tags {
    tags = local.common_tags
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
