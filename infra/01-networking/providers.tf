provider "aws" {
  region = var.project.region

  default_tags {
    tags = local.common_tags
  }
}
