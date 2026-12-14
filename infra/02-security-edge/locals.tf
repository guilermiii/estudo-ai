locals {
  name_prefix = "${var.project.name}-${var.project.environment}"

  common_tags = merge(
    {
      Project     = var.project.name
      Environment = var.project.environment
      ManagedBy   = "Terraform"
      Stack       = "02-security-edge"
    },
    var.project.tags
  )
}
