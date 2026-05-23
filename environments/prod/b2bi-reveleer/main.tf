###################################
# B2BI Reveleer - Native Terraform (AWSCC Provider)
# 837P Professional + 837I Institutional Claims + 834 Enrollment
# Single partnership with three capabilities
###################################

locals {
  application_name = "b2bi-reveleer"

  common_tags = [
    { key = "Environment", value = var.environment },
    { key = "Application", value = local.application_name },
    { key = "ManagedBy", value = "Terraform" },
    { key = "Partner", value = "Reveleer" },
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
# 837P - Transformer + Capability
###################################

resource "awscc_b2bi_transformer" "reveleer_837p_transformer" {
  name   = "${var.prefix_837p}-Inbound-Transformer"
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
    template          = var.validate_edi ? file("${path.module}/mappings/reveleer-837p-mapping.jsonata") : null
    template_language = "JSONATA"
  }

  tags = concat(local.common_tags, [
    { key = "Transaction", value = "837P" },
  ])

  # AWSCC provider returns tags in a different order, triggering
  # spurious updates that AWS rejects on active transformers.
  lifecycle {
    ignore_changes = [tags]
  }
}

resource "awscc_b2bi_capability" "inbound_837p" {
  name = "${var.prefix_837p}-Inbound-Capability"
  type = "edi"

  configuration = {
    edi = {
      capability_direction = "INBOUND"
      transformer_id       = awscc_b2bi_transformer.reveleer_837p_transformer.transformer_id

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
# 837I - Transformer + Capability
###################################

resource "awscc_b2bi_transformer" "reveleer_837i_transformer" {
  name   = "${var.prefix_837i}-Inbound-Transformer"
  status = "active"

  input_conversion = {
    from_format = "X12"
    format_options = {
      x12 = {
        transaction_set = "X12_837_X223"
        version         = "VERSION_5010_HIPAA"
      }
    }
  }

  mapping = {
    template          = var.validate_edi ? file("${path.module}/mappings/reveleer-837i-mapping.jsonata") : null
    template_language = "JSONATA"
  }

  tags = concat(local.common_tags, [
    { key = "Transaction", value = "837I" },
  ])

  lifecycle {
    ignore_changes = [tags]
  }
}

resource "awscc_b2bi_capability" "inbound_837i" {
  name = "${var.prefix_837i}-Inbound-Capability"
  type = "edi"

  configuration = {
    edi = {
      capability_direction = "INBOUND"
      transformer_id       = awscc_b2bi_transformer.reveleer_837i_transformer.transformer_id

      type = {
        x12_details = {
          transaction_set = "X12_837_X223"
          version         = "VERSION_5010_HIPAA"
        }
      }

      input_location = {
        bucket_name = var.s3_bucket_name
        key         = var.s3_837i_input_key
      }

      output_location = {
        bucket_name = var.s3_bucket_name
        key         = var.s3_837i_output_key
      }
    }
  }

  tags = concat(local.common_tags, [
    { key = "Transaction", value = "837I" },
  ])
}

###################################
# 834 - Transformer + Capability
###################################

resource "awscc_b2bi_transformer" "reveleer_834_transformer" {
  name   = "${var.prefix_834}-Inbound-Transformer"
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
    template          = var.validate_edi ? file("${path.module}/mappings/reveleer-834-mapping.jsonata") : null
    template_language = "JSONATA"
  }

  tags = concat(local.common_tags, [
    { key = "Transaction", value = "834" },
  ])

  lifecycle {
    ignore_changes = [tags]
  }
}

resource "awscc_b2bi_capability" "inbound_834" {
  name = "${var.prefix_834}-Inbound-Capability"
  type = "edi"

  configuration = {
    edi = {
      capability_direction = "INBOUND"
      transformer_id       = awscc_b2bi_transformer.reveleer_834_transformer.transformer_id

      type = {
        x12_details = {
          transaction_set = "X12_834_X220"
          version         = "VERSION_5010_HIPAA"
        }
      }

      input_location = {
        bucket_name = var.s3_bucket_name
        key         = var.s3_834_input_key
      }

      output_location = {
        bucket_name = var.s3_bucket_name
        key         = var.s3_834_output_key
      }
    }
  }

  tags = concat(local.common_tags, [
    { key = "Transaction", value = "834" },
  ])
}

###################################
# Partnership - Single Reveleer partnership with all capabilities
###################################

resource "awscc_b2bi_partnership" "reveleer" {
  name       = var.partnership_name
  email      = var.partnership_email
  profile_id = data.terraform_remote_state.b2bi_shared.outputs.profile_id

  capabilities = [
    awscc_b2bi_capability.inbound_837p.capability_id,
    awscc_b2bi_capability.inbound_837i.capability_id,
    awscc_b2bi_capability.inbound_834.capability_id,
  ]

  tags = concat(local.common_tags, [
    { key = "PartnerId", value = "80882" },
  ])
}
