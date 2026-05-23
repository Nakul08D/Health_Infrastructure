###################################
# B2BI CIGNA 834 - Native Terraform (AWSCC Provider)
# Benefit Enrollment Inbound Validation
# PRODUCTION ENVIRONMENT
###################################

locals {
  application_name = "b2bi-cigna-834"

  common_tags = [
    { key = "Environment", value = var.environment },
    { key = "Application", value = local.application_name },
    { key = "ManagedBy", value = "Terraform" },
    { key = "Partner", value = "CIGNA" },
    { key = "TransactionType", value = "834-Enrollment" },
  ]
}

# Reference shared B2BI profile
data "terraform_remote_state" "b2bi_shared" {
  backend = "s3"
  config = {
    bucket = var.terraform_state_bucket
    key    = "b2bi-shared-prod/terraform.tfstate"
    region = "us-east-2"
  }
}

###################################
# Transformer - JSONATA validation/mapping for 834
###################################

resource "awscc_b2bi_transformer" "inbound_834" {
  name   = "${var.prefix}-Inbound-Transformer"
  status = "active"

  input_conversion = {
    from_format = "X12"
    format_options = {
      x12 = {
        transaction_set = "X12_834_X220"
        version         = "VERSION_5010_HIPAA"
      }
    }
  }

  mapping = {
    template          = var.validate_edi ? file("${path.module}/mappings/cigna-834-mapping.jsonata") : null
    template_language = "JSONATA"
  }

  tags = local.common_tags

  lifecycle {
    ignore_changes = [tags]
  }
}

###################################
# Capability - Inbound 834 processing
###################################

resource "awscc_b2bi_capability" "inbound_834" {
  name = "${var.prefix}-Inbound-Capability"
  type = "edi"

  configuration = {
    edi = {
      capability_direction = "INBOUND"
      transformer_id       = awscc_b2bi_transformer.inbound_834.transformer_id

      type = {
        x12_details = {
          transaction_set = "X12_834_X220"
          version         = "VERSION_5010_HIPAA"
        }
      }

      input_location = {
        bucket_name = var.s3_bucket_name
        key         = var.s3_input_key
      }

      output_location = {
        bucket_name = var.s3_bucket_name
        key         = var.s3_output_key
      }
    }
  }

  tags = local.common_tags
}

###################################
# Partnership - CIGNA 834
###################################

resource "awscc_b2bi_partnership" "cigna_834" {
  name         = var.partnership_name
  email        = var.partnership_email
  profile_id   = data.terraform_remote_state.b2bi_shared.outputs.profile_id
  capabilities = [awscc_b2bi_capability.inbound_834.capability_id]

  tags = local.common_tags
}
