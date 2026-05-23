###################################
# B2BI Shared - Profile Resource
# Shared across all B2BI pipelines (837P, 837I, 834)
###################################

locals {
  common_tags = [
    { key = "Environment", value = var.environment },
    { key = "Application", value = "b2bi-shared" },
    { key = "ManagedBy", value = "Terraform" },
  ]
}

resource "awscc_b2bi_profile" "main" {
  name          = var.profile_name
  business_name = var.profile_business_name
  email         = var.profile_email
  phone         = var.profile_phone
  logging       = var.profile_logging

  tags = local.common_tags
}
