###################################
# B2BI PAPA 837P - Native Terraform (AWSCC Provider)
# 837P Professional Claims (Inbound from PAPA)
# Single partnership with one capability (837P)
###################################

locals {
  application_name = "b2bi-papa-837"

  common_tags = [
    { key = "Environment", value = var.environment },
    { key = "Application", value = local.application_name },
    { key = "ManagedBy", value = "Terraform" },
    { key = "Partner", value = "PAPA" },
  ]
}

# Reference shared B2BI profile
data "terraform_remote_state" "b2bi_shared" {
  backend = "s3"
  config = {
    bucket = var.terraform_state_bucket
    key    = "b2bi-shared/terraform.tfstate"
    region = var.aws_region
  }
}

###################################
# 837P - Transformer + Capability
###################################

resource "awscc_b2bi_transformer" "inbound_837p" {
  name   = "${var.prefix}-Inbound-Transformer"
  status = "active"

  input_conversion = {
    from_format = "X12"
    format_options = {
      x12 = {
        transaction_set = "X12_837_X222"
        version         = "VERSION_5010_HIPAA"
      }
    }
  }

  mapping = {
    template          = var.validate_edi ? file("${path.module}/mappings/papa-837p-mapping.jsonata") : null
    template_language = "JSONATA"
  }

  tags = concat(local.common_tags, [
    { key = "Transaction", value = "837P" },
    { key = "TransactionType", value = "837P-Professional" },
  ])

  lifecycle {
    ignore_changes = [tags]
  }
}

resource "awscc_b2bi_capability" "inbound_837p" {
  name = "${var.prefix}-Inbound-Capability"
  type = "edi"

  configuration = {
    edi = {
      capability_direction = "INBOUND"
      transformer_id       = awscc_b2bi_transformer.inbound_837p.transformer_id

      type = {
        x12_details = {
          transaction_set = "X12_837_X222"
          version         = "VERSION_5010_HIPAA"
        }
      }

      input_location = {
        bucket_name = var.s3_bucket_name
        key         = var.s3_837p_input_key
      }

      output_location = {
        bucket_name = var.s3_bucket_name
        key         = var.s3_837p_output_key
      }
    }
  }

  tags = concat(local.common_tags, [
    { key = "Transaction", value = "837P" },
  ])
}

###################################
# Partnership - PAPA Inbound
###################################

resource "awscc_b2bi_partnership" "papa" {
  name       = var.partnership_name
  email      = var.partnership_email
  profile_id = data.terraform_remote_state.b2bi_shared.outputs.profile_id

  capabilities = [
    awscc_b2bi_capability.inbound_837p.capability_id,
  ]

  tags = concat(local.common_tags, [
    { key = "PartnerId", value = "PAPA" },
  ])
}
