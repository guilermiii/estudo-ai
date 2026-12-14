provider "aws" {
  region = var.project.aws_region

  default_tags {
    tags = local.common_tags
  }
}
