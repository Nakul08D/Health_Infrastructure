############################
## NAT Gateway (Shared)   ##
############################

locals {
  env = var.environment != null ? var.environment : "prod"
}

#############################
# IAM Role for ECS Tasks
#############################

resource "aws_iam_role" "ecs_task_execution_role" {
  name = var.task_execution_role_name
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "ecs-tasks.amazonaws.com" }
    }]
  })

  tags = {
    Name        = var.task_execution_role_name
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

resource "aws_iam_role_policy_attachment" "ecs_exec_base" {
  role       = aws_iam_role.ecs_task_execution_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_iam_role_policy_attachment" "ecs_exec_s3" {
  role       = aws_iam_role.ecs_task_execution_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonS3FullAccess"
}

resource "aws_iam_role_policy_attachment" "ecs_exec_sqs" {
  role       = aws_iam_role.ecs_task_execution_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSQSFullAccess"
}

resource "aws_iam_role_policy_attachment" "ecs_exec_secrets" {
  role       = aws_iam_role.ecs_task_execution_role.name
  policy_arn = "arn:aws:iam::aws:policy/SecretsManagerReadWrite"
}

# Use an existing EIP by allocation id
data "aws_eip" "nat" {
  id = var.nat_eip_allocation_id
}

resource "aws_nat_gateway" "shared" {
  count         = var.enable_networking ? 1 : 0
  allocation_id = data.aws_eip.nat.id
  subnet_id     = var.public_subnet_id

  tags = {
    Name        = "nat-${local.env}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

resource "aws_subnet" "private" {
  for_each                = var.enable_networking ? zipmap(var.availability_zones, var.private_subnet_cidrs) : {}
  vpc_id                  = var.vpc_id
  cidr_block              = each.value
  availability_zone       = each.key
  map_public_ip_on_launch = false

  tags = {
    Name        = "private-${local.env}-${each.key}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

resource "aws_route_table" "private" {
  count  = var.enable_networking ? 1 : 0
  vpc_id = var.vpc_id

  tags = {
    Name        = "rt-private-${local.env}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

resource "aws_route" "private_default" {
  count                  = var.enable_networking ? 1 : 0
  route_table_id         = aws_route_table.private[0].id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.shared[0].id
}

resource "aws_route_table_association" "private_assoc" {
  for_each       = var.enable_associations && var.enable_networking ? toset(var.availability_zones) : toset([])
  subnet_id      = aws_subnet.private[each.key].id
  route_table_id = aws_route_table.private[0].id
}

############################
## S3 Buckets (Shared)    ##
############################

resource "aws_s3_bucket" "qhs_xfer_prod" {
  bucket = "qhs-xfer-prod"

  tags = {
    Name        = "qhs-xfer-prod"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

resource "aws_s3_bucket_public_access_block" "qhs_xfer_prod" {
  bucket = aws_s3_bucket.qhs_xfer_prod.id

  # Block ACL-based public access
  block_public_acls  = true
  ignore_public_acls = true

  # Allow bucket policies for public access (required for GetObject policy)
  block_public_policy     = false
  restrict_public_buckets = false
}

# Account-level public access block to allow bucket policies while blocking ACLs
resource "aws_s3_account_public_access_block" "prod" {
  block_public_acls       = true
  ignore_public_acls      = true
  block_public_policy     = false
  restrict_public_buckets = false
}

resource "aws_s3_bucket_server_side_encryption_configuration" "qhs_xfer_prod" {
  bucket = aws_s3_bucket.qhs_xfer_prod.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

# Bucket policy: Public GetObject for cms-provider-directory ONLY, no ListBucket for public
data "aws_caller_identity" "current" {}

data "aws_iam_policy_document" "qhs_xfer_prod_public_pdf" {
  # Statement 1: Allow restricted role to put objects (for internal uploads)
  statement {
    sid    = "AllowRestrictedRolePutObject"
    effect = "Allow"

    principals {
      type        = "AWS"
      identifiers = [var.qhs_xfer_restricted_role_arn]
    }

    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.qhs_xfer_prod.arn}/*"]
  }

  # Statement 2: Allow restricted role to list bucket (for internal operations)
  statement {
    sid    = "AllowRestrictedRoleListBucket"
    effect = "Allow"

    principals {
      type        = "AWS"
      identifiers = [var.qhs_xfer_restricted_role_arn]
    }

    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.qhs_xfer_prod.arn]
  }

  # Statement 3: Allow qualexa-staff user full read access (existing policy - preserved)
  statement {
    sid    = "AllowQualexaStaffReadAccess"
    effect = "Allow"

    principals {
      type        = "AWS"
      identifiers = [var.qualexa_staff_user_arn]
    }

    actions = [
      "s3:GetObject",
      "s3:GetObjectVersion",
      "s3:GetObjectAttributes",
      "s3:GetObjectVersionAttributes",
      "s3:ListBucket",
      "s3:ListBucketVersions"
    ]
    resources = [
      aws_s3_bucket.qhs_xfer_prod.arn,
      "${aws_s3_bucket.qhs_xfer_prod.arn}/*"
    ]
  }

  # Statement 4: Allow PUBLIC GetObject ONLY for the specific CMS Provider Directory PDF
  # This enables direct URL access only to the specific file, not the entire folder
  statement {
    sid = "AllowPublicReadForCMSDirectory"

    principals {
      type        = "AWS"
      identifiers = ["*"]
    }

    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.qhs_xfer_prod.arn}/cms-provider-directory/CMS_Provider_Directory.pdf"]
  }

  # Statement 5: B2BI service permissions for Reveleer EDI processing
  statement {
    sid    = "AllowB2BiReadInput"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["b2bi.amazonaws.com"]
    }

    actions = [
      "s3:GetObject",
      "s3:GetObjectAttributes"
    ]

    resources = [
      "${aws_s3_bucket.qhs_xfer_prod.arn}/reveleer/inbound/837P/input/*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }

  statement {
    sid    = "AllowB2BiWriteOutput"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["b2bi.amazonaws.com"]
    }

    actions = [
      "s3:GetObject",
      "s3:DeleteObject",
      "s3:PutObject",
      "s3:AbortMultipartUpload"
    ]

    resources = [
      "${aws_s3_bucket.qhs_xfer_prod.arn}/reveleer/inbound/837P/output/*",
      "${aws_s3_bucket.qhs_xfer_prod.arn}/reveleer/inbound/837P/failed/*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }

  # Statement 6: B2BI service permissions for Reveleer 837I EDI processing
  statement {
    sid    = "AllowB2BiReadInputReveleer837I"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["b2bi.amazonaws.com"]
    }

    actions = [
      "s3:GetObject",
      "s3:GetObjectAttributes"
    ]

    resources = [
      "${aws_s3_bucket.qhs_xfer_prod.arn}/reveleer/inbound/837I/input/*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }

  statement {
    sid    = "AllowB2BiWriteOutputReveleer837I"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["b2bi.amazonaws.com"]
    }

    actions = [
      "s3:GetObject",
      "s3:DeleteObject",
      "s3:PutObject",
      "s3:AbortMultipartUpload"
    ]

    resources = [
      "${aws_s3_bucket.qhs_xfer_prod.arn}/reveleer/inbound/837I/output/*",
      "${aws_s3_bucket.qhs_xfer_prod.arn}/reveleer/inbound/837I/failed/*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }

  # Statement 7: B2BI service permissions for Reveleer 834 EDI processing
  statement {
    sid    = "AllowB2BiReadInputReveleer834"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["b2bi.amazonaws.com"]
    }

    actions = [
      "s3:GetObject",
      "s3:GetObjectAttributes"
    ]

    resources = [
      "${aws_s3_bucket.qhs_xfer_prod.arn}/reveleer/inbound/834/input/*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }

  statement {
    sid    = "AllowB2BiWriteOutputReveleer834"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["b2bi.amazonaws.com"]
    }

    actions = [
      "s3:GetObject",
      "s3:DeleteObject",
      "s3:PutObject",
      "s3:AbortMultipartUpload"
    ]

    resources = [
      "${aws_s3_bucket.qhs_xfer_prod.arn}/reveleer/inbound/834/output/*",
      "${aws_s3_bucket.qhs_xfer_prod.arn}/reveleer/inbound/834/failed/*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }

  # Statement 8: B2BI service permissions for Cigna 834 EDI processing
  statement {
    sid    = "AllowB2BiReadInputCigna834"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["b2bi.amazonaws.com"]
    }

    actions = [
      "s3:GetObject",
      "s3:GetObjectAttributes"
    ]

    resources = [
      "${aws_s3_bucket.qhs_xfer_prod.arn}/cigna/inbound/834/input/*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }

  statement {
    sid    = "AllowB2BiWriteOutputCigna834"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["b2bi.amazonaws.com"]
    }

    actions = [
      "s3:GetObject",
      "s3:DeleteObject",
      "s3:PutObject",
      "s3:AbortMultipartUpload"
    ]

    resources = [
      "${aws_s3_bucket.qhs_xfer_prod.arn}/cigna/inbound/834/output/*",
      "${aws_s3_bucket.qhs_xfer_prod.arn}/cigna/inbound/834/failed/*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }

  # Statement 9: B2BI service permissions for Avesis 834 EDI processing
  statement {
    sid    = "AllowB2BiReadInputAvesis834"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["b2bi.amazonaws.com"]
    }

    actions = [
      "s3:GetObject",
      "s3:GetObjectAttributes"
    ]

    resources = [
      "${aws_s3_bucket.qhs_xfer_prod.arn}/avesis/inbound/834/input/*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }

  statement {
    sid    = "AllowB2BiWriteOutputAvesis834"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["b2bi.amazonaws.com"]
    }

    actions = [
      "s3:GetObject",
      "s3:DeleteObject",
      "s3:PutObject",
      "s3:AbortMultipartUpload"
    ]

    resources = [
      "${aws_s3_bucket.qhs_xfer_prod.arn}/avesis/inbound/834/output/*",
      "${aws_s3_bucket.qhs_xfer_prod.arn}/avesis/inbound/834/failed/*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }

  # Statement 10: B2BI service permissions for Scripius 834 EDI processing
  statement {
    sid    = "AllowB2BiReadInputScripius834"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["b2bi.amazonaws.com"]
    }

    actions = [
      "s3:GetObject",
      "s3:GetObjectAttributes"
    ]

    resources = [
      "${aws_s3_bucket.qhs_xfer_prod.arn}/scripius/inbound/834/input/*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }

  statement {
    sid    = "AllowB2BiWriteOutputScripius834"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["b2bi.amazonaws.com"]
    }

    actions = [
      "s3:GetObject",
      "s3:DeleteObject",
      "s3:PutObject",
      "s3:AbortMultipartUpload"
    ]

    resources = [
      "${aws_s3_bucket.qhs_xfer_prod.arn}/scripius/inbound/834/output/*",
      "${aws_s3_bucket.qhs_xfer_prod.arn}/scripius/inbound/834/failed/*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }
}

resource "aws_s3_bucket_policy" "qhs_xfer_prod_public_pdf" {
  bucket = aws_s3_bucket.qhs_xfer_prod.id
  policy = data.aws_iam_policy_document.qhs_xfer_prod_public_pdf.json
}

############################
## Secrets Manager        ##
############################

resource "aws_secretsmanager_secret" "smtp_config" {
  name        = "qualexa/dev/smtp/office365/config"
  description = "SMTP configuration for Office 365 (Qualexa Healthcare) - contains username, password, host, and port"

  tags = {
    Name        = "smtp-config-office365-dev"
    Environment = "dev"
    ManagedBy   = "Terraform"
  }
}

resource "aws_secretsmanager_secret_version" "smtp_config" {
  secret_id     = aws_secretsmanager_secret.smtp_config.id
  secret_string = jsonencode(var.smtp_config)
}

resource "aws_secretsmanager_secret" "sftp_config" {
  name        = "qualexa/dev/sftp/nations-benefits/config"
  description = "SFTP configuration for Nations Benefits - contains username, password, host, and port"

  tags = {
    Name        = "sftp-config-nations-benefits-dev"
    Environment = "dev"
    ManagedBy   = "Terraform"
  }
}

resource "aws_secretsmanager_secret_version" "sftp_config" {
  secret_id     = aws_secretsmanager_secret.sftp_config.id
  secret_string = jsonencode(var.sftp_config)
}

resource "aws_secretsmanager_secret" "greenback_health_sftp_config" {
  name        = "qualexa/sftp/greenback-health/config"
  description = "SFTP configuration for Greenback Health - contains username, password, host, and port"

  tags = {
    Name        = "sftp-config-greenback-health-${local.env}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

resource "aws_secretsmanager_secret_version" "greenback_health_sftp_config" {
  secret_id     = aws_secretsmanager_secret.greenback_health_sftp_config.id
  secret_string = jsonencode(var.greenback_health_sftp_config)
}

resource "aws_secretsmanager_secret" "sunfire_sftp_config" {
  name        = "qualexa/sftp/sunfire/config"
  description = "SFTP configuration for Sunfire - contains hostname, username, and password"

  tags = {
    Name        = "sftp-config-sunfire-${local.env}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

resource "aws_secretsmanager_secret_version" "sunfire_sftp_config" {
  secret_id     = aws_secretsmanager_secret.sunfire_sftp_config.id
  secret_string = jsonencode(var.sunfire_sftp_config)
}

resource "aws_secretsmanager_secret" "nomi_sftp_config" {
  name        = "qualexa/sftp/nomi-card-id/config"
  description = "SFTP configuration for Nomi Card ID - contains username, host, port, and privateKey"

  tags = {
    Name        = "sftp-config-nomi-card-id-${local.env}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

resource "aws_secretsmanager_secret_version" "nomi_sftp_config" {
  secret_id     = aws_secretsmanager_secret.nomi_sftp_config.id
  secret_string = jsonencode(var.nomi_sftp_config)
}

resource "aws_secretsmanager_secret" "cas_benefits_sftp_credentials" {
  name        = "qualexa/sftp/cas-benefits/credentials"
  description = "SFTP credentials for CAS Benefits access"

  tags = {
    Name        = "sftp-cas-benefits-credentials"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

resource "aws_secretsmanager_secret_version" "cas_benefits_sftp_credentials" {
  secret_id     = aws_secretsmanager_secret.cas_benefits_sftp_credentials.id
  secret_string = jsonencode(var.cas_benefits_sftp_credentials)
}

resource "aws_secretsmanager_secret" "sds_ftp_config" {
  name        = "qualexa/ftp/smart-data-solutions/config"
  description = "FTP configuration for Smart Data Solutions (SDS) - contains HOST, USERNAME, PASSWORD, and PORT"

  tags = {
    Name        = "ftp-config-smart-data-solutions-${local.env}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

resource "aws_secretsmanager_secret_version" "sds_ftp_config" {
  secret_id     = aws_secretsmanager_secret.sds_ftp_config.id
  secret_string = jsonencode(var.sds_ftp_config)
}

############################
## Secrets Manager        ##
## (Imported Resources)   ##
############################

resource "aws_secretsmanager_secret" "connecture_cms_key" {
  name                    = "connecture-cms-key"
  description             = "connecture cms key details"
  recovery_window_in_days = 30

  tags = {
    Name        = "connecture-cms-key"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

resource "aws_secretsmanager_secret_version" "connecture_cms_key" {
  secret_id     = aws_secretsmanager_secret.connecture_cms_key.id
  secret_string = jsonencode(var.connecture_cms_key_config)
}

resource "aws_secretsmanager_secret" "akos_md_sftp_config" {
  name        = "qualexa/sftp/akos-md/config"
  description = "SFTP configuration for AKOS MD - contains username, password, host, and port"

  tags = {
    Name        = "sftp-config-akos-md-${local.env}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

resource "aws_secretsmanager_secret_version" "akos_md_sftp_config" {
  secret_id     = aws_secretsmanager_secret.akos_md_sftp_config.id
  secret_string = jsonencode(var.akos_md_sftp_config)
}

resource "aws_secretsmanager_secret" "medxoom_sftp_config" {
  name        = "qualexa/sftp/medxoom/config"
  description = "SFTP configuration for Medxoom - contains username, password, host, and port"

  tags = {
    Name        = "sftp-config-medxoom-${local.env}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

resource "aws_secretsmanager_secret_version" "medxoom_sftp_config" {
  secret_id     = aws_secretsmanager_secret.medxoom_sftp_config.id
  secret_string = jsonencode(var.medxoom_sftp_config)
}

# AMPS - Secret already exists in AWS - skipping to avoid duplicate
# resource "aws_secretsmanager_secret" "amps_sftp_config" {
#   name        = "qualexa/sftp/amps/config"
#   description = "SFTP configuration for AMPS (Advanced Pricing) - contains username, password, host, and port"
# 
#   tags = {
#     Name        = "sftp-config-amps-${local.env}"
#     Environment = local.env
#     ManagedBy   = "Terraform"
#   }
# }
# 
# resource "aws_secretsmanager_secret_version" "amps_sftp_config" {
#   secret_id     = aws_secretsmanager_secret.amps_sftp_config.id
#   secret_string = jsonencode(var.amps_sftp_config)
# }

# Avesis - Secret already exists in AWS - skipping to avoid duplicate
# resource "aws_secretsmanager_secret" "avesis_sftp_config" {
#   name        = "qualexa/sftp/avesis/config"
#   description = "SFTP configuration for Avesis - contains username, password, host, and port"
# 
#   tags = {
#     Name        = "sftp-config-avesis-${local.env}"
#     Environment = local.env
#     ManagedBy   = "Terraform"
#   }
# }
# 
# resource "aws_secretsmanager_secret_version" "avesis_sftp_config" {
#   secret_id     = aws_secretsmanager_secret.avesis_sftp_config.id
#   secret_string = jsonencode(var.avesis_sftp_config)
# }

resource "aws_secretsmanager_secret" "baseload_ftp_config" {
  name        = "qualexa/ftp/baseload/config"
  description = "FTP configuration for Baseload - contains username, password, host, and port"

  tags = {
    Name        = "ftp-config-baseload-${local.env}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

resource "aws_secretsmanager_secret_version" "baseload_ftp_config" {
  secret_id     = aws_secretsmanager_secret.baseload_ftp_config.id
  secret_string = jsonencode(var.baseload_ftp_config)
}

# CapitalRx - Secret already exists in AWS - skipping to avoid duplicate
# resource "aws_secretsmanager_secret" "capital_rx_sftp_config" {
#   name        = "qualexa/sftp/capital-rx/config"
#   description = "SFTP configuration for CapitalRx - contains username, password, host, and port"
# 
#   tags = {
#     Name        = "sftp-config-capital-rx-${local.env}"
#     Environment = local.env
#     ManagedBy   = "Terraform"
#   }
# }
# 
# resource "aws_secretsmanager_secret_version" "capital_rx_sftp_config" {
#   secret_id     = aws_secretsmanager_secret.capital_rx_sftp_config.id
#   secret_string = jsonencode(var.capital_rx_sftp_config)
# }

resource "aws_secretsmanager_secret" "cedar_gate_sftp_config" {
  name        = "qualexa/sftp/cedar-gate/config"
  description = "SFTP configuration for Cedar Gate - contains username, password, host, and port"

  tags = {
    Name        = "sftp-config-cedar-gate-${local.env}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

resource "aws_secretsmanager_secret_version" "cedar_gate_sftp_config" {
  secret_id     = aws_secretsmanager_secret.cedar_gate_sftp_config.id
  secret_string = jsonencode(var.cedar_gate_sftp_config)
}

# Cervey - Secret already exists in AWS - skipping to avoid duplicate
# resource "aws_secretsmanager_secret" "cervey_sftp_config" {
#   name        = "qualexa/sftp/cervey/config"
#   description = "SFTP configuration for Cervey - contains username, password, host, and port"
# 
#   tags = {
#     Name        = "sftp-config-cervey-${local.env}"
#     Environment = local.env
#     ManagedBy   = "Terraform"
#   }
# }
# 
# resource "aws_secretsmanager_secret_version" "cervey_sftp_config" {
#   secret_id     = aws_secretsmanager_secret.cervey_sftp_config.id
#   secret_string = jsonencode(var.cervey_sftp_config)
# }

resource "aws_secretsmanager_secret" "connecture_drx_sftp_config" {
  name        = "qualexa/sftp/connecture-drx/config"
  description = "SFTP configuration for Connecture (DRx) - contains username, password, host, and port"

  tags = {
    Name        = "sftp-config-connecture-drx-${local.env}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

resource "aws_secretsmanager_secret_version" "connecture_drx_sftp_config" {
  secret_id     = aws_secretsmanager_secret.connecture_drx_sftp_config.id
  secret_string = jsonencode(var.connecture_drx_sftp_config)
}

resource "aws_secretsmanager_secret" "ebenefits_sftp_config" {
  name        = "qualexa/sftp/ebenefits/config"
  description = "SFTP configuration for eBenefits - contains username, password, host, and port"

  tags = {
    Name        = "sftp-config-ebenefits-${local.env}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

resource "aws_secretsmanager_secret_version" "ebenefits_sftp_config" {
  secret_id     = aws_secretsmanager_secret.ebenefits_sftp_config.id
  secret_string = jsonencode(var.ebenefits_sftp_config)
}

resource "aws_secretsmanager_secret" "health_delegates_sftp_config" {
  name        = "qualexa/sftp/health-delegates/config"
  description = "SFTP configuration for Health Delegates - contains username, password, host, and port"

  tags = {
    Name        = "sftp-config-health-delegates-${local.env}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

resource "aws_secretsmanager_secret_version" "health_delegates_sftp_config" {
  secret_id     = aws_secretsmanager_secret.health_delegates_sftp_config.id
  secret_string = jsonencode(var.health_delegates_sftp_config)
}

# Medwatch - Secret already exists in AWS - skipping to avoid duplicate
# resource "aws_secretsmanager_secret" "medwatch_sftp_config" {
#   name        = "qualexa/sftp/medwatch/config"
#   description = "SFTP configuration for Medwatch - contains username, password, host, and port"
# 
#   tags = {
#     Name        = "sftp-config-medwatch-${local.env}"
#     Environment = local.env
#     ManagedBy   = "Terraform"
#   }
# }
# 
# resource "aws_secretsmanager_secret_version" "medwatch_sftp_config" {
#   secret_id     = aws_secretsmanager_secret.medwatch_sftp_config.id
#   secret_string = jsonencode(var.medwatch_sftp_config)
# }

resource "aws_secretsmanager_secret" "multiplan_sftp_config" {
  name        = "qualexa/sftp/multiplan/config"
  description = "SFTP configuration for MultiPlan - contains username, password, host, and port"

  tags = {
    Name        = "sftp-config-multiplan-${local.env}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

resource "aws_secretsmanager_secret_version" "multiplan_sftp_config" {
  secret_id     = aws_secretsmanager_secret.multiplan_sftp_config.id
  secret_string = jsonencode(var.multiplan_sftp_config)
}

resource "aws_secretsmanager_secret" "payer_compass_sftp_config" {
  name        = "qualexa/sftp/payer-compass/config"
  description = "SFTP configuration for Payer Compass - contains username, password, host, and port"

  tags = {
    Name        = "sftp-config-payer-compass-${local.env}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

resource "aws_secretsmanager_secret_version" "payer_compass_sftp_config" {
  secret_id     = aws_secretsmanager_secret.payer_compass_sftp_config.id
  secret_string = jsonencode(var.payer_compass_sftp_config)
}

resource "aws_secretsmanager_secret" "qualexa_sftp_config" {
  name        = "qualexa/sftp/qualexa-internal/config"
  description = "SFTP configuration for Qualexa internal access - contains username, password, host, and port"

  tags = {
    Name        = "sftp-config-qualexa-internal-${local.env}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

resource "aws_secretsmanager_secret_version" "qualexa_sftp_config" {
  secret_id     = aws_secretsmanager_secret.qualexa_sftp_config.id
  secret_string = jsonencode(var.qualexa_sftp_config)
}

resource "aws_secretsmanager_secret" "scripius_all_other_sftp_config" {
  name        = "qualexa/sftp/scripius-all-other/config"
  description = "SFTP configuration for Scripius (All Other) - contains username, password, host, and port"

  tags = {
    Name        = "sftp-config-scripius-all-other-${local.env}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

resource "aws_secretsmanager_secret_version" "scripius_all_other_sftp_config" {
  secret_id     = aws_secretsmanager_secret.scripius_all_other_sftp_config.id
  secret_string = jsonencode(var.scripius_all_other_sftp_config)
}

# Scripius Elig - Secret already exists in AWS - skipping to avoid duplicate
# resource "aws_secretsmanager_secret" "scripius_elig_sftp_config" {
#   name        = "qualexa/sftp/scripius-elig/config"
#   description = "SFTP configuration for Scripius (Eligibility) - contains username, password, host, and port"
# 
#   tags = {
#     Name        = "sftp-config-scripius-elig-${local.env}"
#     Environment = local.env
#     ManagedBy   = "Terraform"
#   }
# }
# 
# resource "aws_secretsmanager_secret_version" "scripius_elig_sftp_config" {
#   secret_id     = aws_secretsmanager_secret.scripius_elig_sftp_config.id
#   secret_string = jsonencode(var.scripius_elig_sftp_config)
# }

resource "aws_secretsmanager_secret" "stone_mtn_sftp_config" {
  name        = "qualexa/sftp/stone-mtn/config"
  description = "SFTP configuration for Stone Mountain - contains username, password, host, and port"

  tags = {
    Name        = "sftp-config-stone-mtn-${local.env}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

resource "aws_secretsmanager_secret_version" "stone_mtn_sftp_config" {
  secret_id     = aws_secretsmanager_secret.stone_mtn_sftp_config.id
  secret_string = jsonencode(var.stone_mtn_sftp_config)
}

resource "aws_secretsmanager_secret" "welldyne_sftp_config" {
  name        = "qualexa/sftp/welldyne/config"
  description = "SFTP configuration for Welldyne - contains username, password, host, and port"

  tags = {
    Name        = "sftp-config-welldyne-${local.env}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

resource "aws_secretsmanager_secret_version" "welldyne_sftp_config" {
  secret_id     = aws_secretsmanager_secret.welldyne_sftp_config.id
  secret_string = jsonencode(var.welldyne_sftp_config)
}

resource "aws_secretsmanager_secret" "zelis_connecture_sftp_config" {
  name        = "qualexa/sftp/zelis-connecture/config"
  description = "SFTP configuration for Zelis Connecture - contains username, password, host, and port"

  tags = {
    Name        = "sftp-config-zelis-connecture-${local.env}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

resource "aws_secretsmanager_secret_version" "zelis_connecture_sftp_config" {
  secret_id     = aws_secretsmanager_secret.zelis_connecture_sftp_config.id
  secret_string = jsonencode(var.zelis_connecture_sftp_config)
}

resource "aws_secretsmanager_secret" "zelis_prod_sftp_config" {
  name        = "qualexa/sftp/zelis-prod/config"
  description = "SFTP configuration for Zelis Production - contains username, password, host, and port"

  tags = {
    Name        = "sftp-config-zelis-prod-${local.env}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

resource "aws_secretsmanager_secret_version" "zelis_prod_sftp_config" {
  secret_id     = aws_secretsmanager_secret.zelis_prod_sftp_config.id
  secret_string = jsonencode(var.zelis_prod_sftp_config)
}

############################
## SQS Queue              ##
############################

resource "aws_sqs_queue" "coreapi_job_runner" {
  name                       = "QHSCOREAPIJOBRUNNER-PROD"
  delay_seconds              = 0
  max_message_size           = 262144
  message_retention_seconds  = 1209600 # 14 days
  receive_wait_time_seconds  = 0
  visibility_timeout_seconds = 300

  tags = {
    Name        = "QHSCOREAPIJOBRUNNER-PROD"
    Environment = local.env
    Project     = "data-pipelines-python"
    Purpose     = "Job runner queue for CoreAPI"
    ManagedBy   = "Terraform"
  }
}

resource "aws_sqs_queue" "coreapi_job_runner_dlq" {
  name                      = "QHSCOREAPIJOBRUNNER-PROD-DLQ"
  delay_seconds             = 0
  max_message_size          = 262144
  message_retention_seconds = 1209600 # 14 days
  receive_wait_time_seconds = 0

  tags = {
    Name        = "QHSCOREAPIJOBRUNNER-PROD-DLQ"
    Environment = local.env
    Project     = "data-pipelines-python"
    Purpose     = "Dead letter queue for CoreAPI job runner"
    ManagedBy   = "Terraform"
  }
}

resource "aws_sqs_queue_redrive_policy" "coreapi_job_runner" {
  queue_url = aws_sqs_queue.coreapi_job_runner.id
  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.coreapi_job_runner_dlq.arn
    maxReceiveCount     = 3
  })
}

# Queue policy to allow S3 bucket to send event notifications
data "aws_iam_policy_document" "coreapi_job_runner_sqs_policy" {
  statement {
    sid    = "AllowS3ToSendNotifications"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["s3.amazonaws.com"]
    }

    actions   = ["sqs:SendMessage"]
    resources = [aws_sqs_queue.coreapi_job_runner.arn]

    condition {
      test     = "ArnEquals"
      variable = "aws:SourceArn"
      values   = [aws_s3_bucket.qhs_xfer_prod.arn]
    }
  }
}

resource "aws_sqs_queue_policy" "coreapi_job_runner" {
  queue_url = aws_sqs_queue.coreapi_job_runner.id
  policy    = data.aws_iam_policy_document.coreapi_job_runner_sqs_policy.json
}

############################
## Data Pipelines Python  ##
## SQS Queue              ##
############################

resource "aws_sqs_queue" "data_pipelines_python" {
  name                       = "data-pipelines-python-queue-prod"
  delay_seconds              = 0
  max_message_size           = 262144
  message_retention_seconds  = 1209600 # 14 days
  receive_wait_time_seconds  = 0
  visibility_timeout_seconds = 300

  tags = {
    Name        = "data-pipelines-python-queue-prod"
    Environment = local.env
    Project     = "data-pipelines-python"
    Purpose     = "Main queue for data pipelines python processing"
    ManagedBy   = "Terraform"
  }
}

resource "aws_sqs_queue" "data_pipelines_python_dlq" {
  name                      = "data-pipelines-python-queue-prod-dlq"
  delay_seconds             = 0
  max_message_size          = 262144
  message_retention_seconds = 1209600 # 14 days
  receive_wait_time_seconds = 0

  tags = {
    Name        = "data-pipelines-python-queue-prod-dlq"
    Environment = local.env
    Project     = "data-pipelines-python"
    Purpose     = "Dead letter queue for data pipelines python"
    ManagedBy   = "Terraform"
  }
}

resource "aws_sqs_queue_redrive_policy" "data_pipelines_python" {
  queue_url = aws_sqs_queue.data_pipelines_python.id
  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.data_pipelines_python_dlq.arn
    maxReceiveCount     = 3
  })
}

# Queue policy to allow S3 bucket to send event notifications
data "aws_iam_policy_document" "data_pipelines_python_sqs_policy" {
  statement {
    sid    = "AllowS3ToSendNotifications"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["s3.amazonaws.com"]
    }

    actions   = ["sqs:SendMessage"]
    resources = [aws_sqs_queue.data_pipelines_python.arn]

    condition {
      test     = "ArnEquals"
      variable = "aws:SourceArn"
      values   = [aws_s3_bucket.qhs_xfer_prod.arn]
    }
  }
}

resource "aws_sqs_queue_policy" "data_pipelines_python" {
  queue_url = aws_sqs_queue.data_pipelines_python.id
  policy    = data.aws_iam_policy_document.data_pipelines_python_sqs_policy.json
}

############################
## B2BI S3 Event          ##
## Notifications          ##
############################

resource "aws_s3_bucket_notification" "qhs_xfer_prod_notifications" {
  bucket = aws_s3_bucket.qhs_xfer_prod.id

  # Reveleer 834 output → CoreAPI job runner queue
  queue {
    queue_arn     = aws_sqs_queue.coreapi_job_runner.arn
    events        = ["s3:ObjectCreated:*"]
    filter_prefix = "reveleer/inbound/834/output/"
  }

  # Cigna 834 output → data-pipelines-python queue
  queue {
    queue_arn     = aws_sqs_queue.data_pipelines_python.arn
    events        = ["s3:ObjectCreated:*"]
    filter_prefix = "cigna/inbound/834/output/"
  }

  # Avesis 834 output → data-pipelines-python queue
  queue {
    queue_arn     = aws_sqs_queue.data_pipelines_python.arn
    events        = ["s3:ObjectCreated:*"]
    filter_prefix = "avesis/inbound/834/output/"
  }

  # Scripius 834 output → data-pipelines-python queue
  queue {
    queue_arn     = aws_sqs_queue.data_pipelines_python.arn
    events        = ["s3:ObjectCreated:*"]
    filter_prefix = "scripius/inbound/834/output/"
  }

  # Reveleer 837P output → data-pipelines-python queue
  queue {
    queue_arn     = aws_sqs_queue.data_pipelines_python.arn
    events        = ["s3:ObjectCreated:*"]
    filter_prefix = "reveleer/inbound/837P/output/"
  }

  # Reveleer 837I output → data-pipelines-python queue
  queue {
    queue_arn     = aws_sqs_queue.data_pipelines_python.arn
    events        = ["s3:ObjectCreated:*"]
    filter_prefix = "reveleer/inbound/837I/output/"
  }
}

############################
## AWS Transfer Family    ##
## (SFTP Endpoint)        ##
############################

# Security group for Transfer Family SFTP endpoint
resource "aws_security_group" "transfer_family" {
  count       = var.enable_transfer_family_sftp && length(var.transfer_family_security_group_ids) == 0 ? 1 : 0
  name        = "transfer-family-sftp-${local.env}"
  description = "Security group for AWS Transfer Family SFTP endpoint"
  vpc_id      = var.vpc_id

  # Allow inbound SFTP (port 22)
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "Allow SFTP from anywhere"
  }

  # Allow all outbound traffic (for S3 access and logging)
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
    description = "Allow all outbound traffic"
  }

  tags = {
    Name        = "transfer-family-sftp-${local.env}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

# IAM role for Transfer Family to access S3
resource "aws_iam_role" "transfer_family_role" {
  count = var.enable_transfer_family_sftp ? 1 : 0
  name  = "transfer-family-s3-access-${local.env}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "transfer.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name        = "transfer-family-s3-access-${local.env}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

# IAM policy for Transfer Family to access qhs-xfer-prod bucket
resource "aws_iam_role_policy" "transfer_family_s3_policy" {
  count = var.enable_transfer_family_sftp ? 1 : 0
  name  = "transfer-family-qhs-xfer-prod-access"
  role  = aws_iam_role.transfer_family_role[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowS3BucketAccess"
        Effect = "Allow"
        Action = [
          "s3:ListBucket",
          "s3:GetBucketVersioning"
        ]
        Resource = aws_s3_bucket.qhs_xfer_prod.arn
      },
      {
        Sid    = "AllowS3ObjectAccess"
        Effect = "Allow"
        Action = [
          "s3:PutObject",
          "s3:GetObject",
          "s3:DeleteObject",
          "s3:GetObjectVersion"
        ]
        Resource = "${aws_s3_bucket.qhs_xfer_prod.arn}/*"
      }
    ]
  })
}

# CloudWatch Log Group for Transfer Family
resource "aws_cloudwatch_log_group" "transfer_family" {
  count             = var.enable_transfer_family_sftp && var.transfer_family_enable_logging ? 1 : 0
  name              = "/aws/transfer-family/sftp-${local.env}"
  retention_in_days = var.transfer_family_log_retention_days

  tags = {
    Name        = "transfer-family-sftp-logs-${local.env}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

# IAM role for Transfer Family CloudWatch logging
resource "aws_iam_role" "transfer_family_logging_role" {
  count = var.enable_transfer_family_sftp && var.transfer_family_enable_logging ? 1 : 0
  name  = "transfer-family-logging-${local.env}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "transfer.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name        = "transfer-family-logging-${local.env}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

# IAM policy for CloudWatch logging
resource "aws_iam_role_policy" "transfer_family_logging_policy" {
  count = var.enable_transfer_family_sftp && var.transfer_family_enable_logging ? 1 : 0
  name  = "transfer-family-logging-policy"
  role  = aws_iam_role.transfer_family_logging_role[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowCloudWatchLogging"
        Effect = "Allow"
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "${aws_cloudwatch_log_group.transfer_family[0].arn}:*"
      }
    ]
  })
}

############################
## Cognito User Pool      ##
## (Password Auth)        ##
############################

# Cognito User Pool for password-based SFTP authentication
resource "aws_cognito_user_pool" "sftp_users" {
  count = var.enable_transfer_family_sftp ? 1 : 0
  name  = "transfer-family-sftp-users-${local.env}"

  # Password policy
  password_policy {
    minimum_length    = 12
    require_lowercase = true
    require_uppercase = true
    require_numbers   = true
    require_symbols   = true
  }

  # Allow users to sign in with username
  alias_attributes = ["preferred_username"]

  # Admin creates users
  admin_create_user_config {
    allow_admin_create_user_only = true
  }

  # Custom attributes for Transfer Family configuration
  schema {
    name                     = "iam_role"
    attribute_data_type      = "String"
    mutable                  = true
    required                 = false
    developer_only_attribute = false

    string_attribute_constraints {
      min_length = 0
      max_length = 256
    }
  }

  schema {
    name                     = "home_directory"
    attribute_data_type      = "String"
    mutable                  = true
    required                 = false
    developer_only_attribute = false

    string_attribute_constraints {
      min_length = 0
      max_length = 256
    }
  }

  schema {
    name                     = "s3_bucket"
    attribute_data_type      = "String"
    mutable                  = true
    required                 = false
    developer_only_attribute = false

    string_attribute_constraints {
      min_length = 0
      max_length = 256
    }
  }

  tags = {
    Name        = "transfer-family-sftp-users-${local.env}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

# Cognito User Pool Client for Transfer Family authentication
resource "aws_cognito_user_pool_client" "sftp_client" {
  count        = var.enable_transfer_family_sftp ? 1 : 0
  name         = "transfer-family-sftp-client-${local.env}"
  user_pool_id = aws_cognito_user_pool.sftp_users[0].id

  explicit_auth_flows = [
    "ALLOW_USER_PASSWORD_AUTH",
    "ALLOW_ADMIN_USER_PASSWORD_AUTH",
    "ALLOW_REFRESH_TOKEN_AUTH"
  ]

  prevent_user_existence_errors = "ENABLED"
}

############################
## Lambda Identity Provider##
############################

# IAM role for Lambda function
resource "aws_iam_role" "transfer_family_lambda" {
  count = var.enable_transfer_family_sftp ? 1 : 0
  name  = "transfer-family-lambda-${local.env}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name        = "transfer-family-lambda-${local.env}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

# Lambda policy to access Cognito, Secrets Manager, and CloudWatch
resource "aws_iam_role_policy" "transfer_family_lambda_policy" {
  count = var.enable_transfer_family_sftp ? 1 : 0
  name  = "transfer-family-lambda-policy"
  role  = aws_iam_role.transfer_family_lambda[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowCognitoAuth"
        Effect = "Allow"
        Action = [
          "cognito-idp:AdminInitiateAuth",
          "cognito-idp:AdminGetUser"
        ]
        Resource = aws_cognito_user_pool.sftp_users[0].arn
      },
      {
        Sid    = "AllowSecretsManagerRead"
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue"
        ]
        Resource = "arn:aws:secretsmanager:${var.aws_region}:*:secret:transfer-family/ssh-keys/*"
      },
      {
        Sid    = "AllowCloudWatchLogs"
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "arn:aws:logs:${var.aws_region}:*:log-group:/aws/lambda/transfer-family-auth-*"
      }
    ]
  })
}

# Lambda function for custom authentication
resource "aws_lambda_function" "transfer_family_auth" {
  count         = var.enable_transfer_family_sftp ? 1 : 0
  filename      = "${path.module}/lambda/transfer_auth.zip"
  function_name = "transfer-family-auth-${local.env}"
  role          = aws_iam_role.transfer_family_lambda[0].arn
  handler       = "index.handler"
  runtime       = "python3.11"
  timeout       = 30

  source_code_hash = fileexists("${path.module}/lambda/transfer_auth.zip") ? filebase64sha256("${path.module}/lambda/transfer_auth.zip") : null

  environment {
    variables = {
      USER_POOL_ID        = aws_cognito_user_pool.sftp_users[0].id
      USER_POOL_CLIENT_ID = aws_cognito_user_pool_client.sftp_client[0].id
      AWS_REGION_NAME     = var.aws_region
    }
  }

  tags = {
    Name        = "transfer-family-auth-${local.env}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }

  lifecycle {
    ignore_changes = [source_code_hash]
  }
}

# Lambda permission for Transfer Family to invoke
resource "aws_lambda_permission" "transfer_family_invoke" {
  count         = var.enable_transfer_family_sftp ? 1 : 0
  statement_id  = "AllowTransferFamilyInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.transfer_family_auth[0].function_name
  principal     = "transfer.amazonaws.com"
  source_arn    = aws_transfer_server.sftp[0].arn
}

# AWS Transfer Family SFTP Server
resource "aws_transfer_server" "sftp" {
  count                  = var.enable_transfer_family_sftp ? 1 : 0
  identity_provider_type = "AWS_LAMBDA"
  function               = aws_lambda_function.transfer_family_auth[0].arn
  endpoint_type          = var.transfer_family_endpoint_type
  protocols              = ["SFTP"]

  # VPC configuration (only if endpoint_type is VPC)
  dynamic "endpoint_details" {
    for_each = var.transfer_family_endpoint_type == "VPC" ? [1] : []
    content {
      vpc_id             = var.vpc_id
      subnet_ids         = length(var.transfer_family_vpc_subnet_ids) > 0 ? var.transfer_family_vpc_subnet_ids : [aws_subnet.private[keys(aws_subnet.private)[0]].id, aws_subnet.private[keys(aws_subnet.private)[1]].id]
      security_group_ids = length(var.transfer_family_security_group_ids) > 0 ? var.transfer_family_security_group_ids : [aws_security_group.transfer_family[0].id]
    }
  }

  # Logging configuration
  logging_role = var.transfer_family_enable_logging ? aws_iam_role.transfer_family_logging_role[0].arn : null

  force_destroy = false

  tags = {
    Name        = "sftp-server-${local.env}"
    Environment = local.env
    Purpose     = "Partner SFTP access to qhs-xfer-prod bucket"
    ManagedBy   = "Terraform"
  }
}
############################
## Transfer Family SFTP    ##
## Users Configuration     ##
############################

# IAM role for qualexa-staff SFTP user
resource "aws_iam_role" "transfer_family_qualexa_staff" {
  count = var.enable_transfer_family_sftp ? 1 : 0
  name  = "transfer-family-qualexa-staff-${local.env}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "transfer.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name        = "transfer-family-qualexa-staff-${local.env}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

# IAM policy for qualexa-staff user to access qhs-xfer-prod bucket
resource "aws_iam_role_policy" "transfer_family_qualexa_staff_s3" {
  count = var.enable_transfer_family_sftp ? 1 : 0
  name  = "transfer-family-qualexa-staff-s3-access"
  role  = aws_iam_role.transfer_family_qualexa_staff[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowS3BucketAccess"
        Effect = "Allow"
        Action = [
          "s3:ListBucket",
          "s3:GetBucketVersioning"
        ]
        Resource = aws_s3_bucket.qhs_xfer_prod.arn
      },
      {
        Sid    = "AllowS3ObjectAccess"
        Effect = "Allow"
        Action = [
          "s3:PutObject",
          "s3:GetObject",
          "s3:DeleteObject",
          "s3:GetObjectVersion"
        ]
        Resource = "${aws_s3_bucket.qhs_xfer_prod.arn}/*"
      }
    ]
  })
}

# Cognito user for qualexa-staff (password authentication)
resource "aws_cognito_user" "qualexa_staff" {
  count        = var.enable_transfer_family_sftp ? 1 : 0
  user_pool_id = aws_cognito_user_pool.sftp_users[0].id
  username     = "qualexa-staff"

  password = var.transfer_family_qualexa_staff_password != "" ? var.transfer_family_qualexa_staff_password : null

  attributes = {
    "custom:iam_role"       = aws_iam_role.transfer_family_qualexa_staff[0].arn
    "custom:home_directory" = "/${aws_s3_bucket.qhs_xfer_prod.id}"
    "custom:s3_bucket"      = aws_s3_bucket.qhs_xfer_prod.id
  }

  lifecycle {
    # Preserve existing user attributes to avoid Terraform flipping between custom/non-custom keys
    ignore_changes = [password, attributes]
  }
}

############################
## Transfer Family SFTP    ##
## Baldwin County User     ##
############################

resource "aws_iam_role" "transfer_family_baldwin_county" {
  count = var.enable_transfer_family_sftp ? 1 : 0
  name  = "transfer-family-baldwin-county-${local.env}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "transfer.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name        = "transfer-family-baldwin-county-${local.env}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

resource "aws_iam_role_policy" "transfer_family_baldwin_county_s3" {
  count = var.enable_transfer_family_sftp ? 1 : 0
  name  = "transfer-family-baldwin-county-s3-access"
  role  = aws_iam_role.transfer_family_baldwin_county[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "AllowListBaldwinCountyFolder"
        Effect   = "Allow"
        Action   = ["s3:ListBucket"]
        Resource = aws_s3_bucket.qhs_xfer_prod.arn
        Condition = {
          StringLike = {
            "s3:prefix" = ["baldwin-county/*", "baldwin-county"]
          }
        }
      },
      {
        Sid    = "AllowObjectAccessBaldwinCounty"
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:GetObjectVersion",
          "s3:PutObject"
        ]
        Resource = "${aws_s3_bucket.qhs_xfer_prod.arn}/baldwin-county/*"
      }
    ]
  })
}

resource "aws_cognito_user" "baldwin_county" {
  count        = var.enable_transfer_family_sftp ? 1 : 0
  user_pool_id = aws_cognito_user_pool.sftp_users[0].id
  username     = "baldwin-county"

  password = var.transfer_family_baldwin_county_password != "" ? var.transfer_family_baldwin_county_password : null

  attributes = {
    "custom:iam_role"       = aws_iam_role.transfer_family_baldwin_county[0].arn
    "custom:home_directory" = "/${aws_s3_bucket.qhs_xfer_prod.id}/baldwin-county"
    "custom:s3_bucket"      = aws_s3_bucket.qhs_xfer_prod.id
  }

  lifecycle {
    ignore_changes = [password, attributes]
  }
}

############################
## App Log Archive Bucket ##
## (HIPAA/CMIA Compliant) ##
############################

# KMS key for log archive encryption
# SSE-KMS is required for HIPAA compliance (45 CFR 164.312(a)(2)(iv))
resource "aws_kms_key" "app_log_archive" {
  description             = "KMS key for app log archive bucket (HIPAA/CA CMIA compliance)"
  deletion_window_in_days = 30
  enable_key_rotation     = true

  tags = {
    Name        = "app-log-archive-kms-${local.env}"
    Environment = local.env
    Application = "log-archive"
    ManagedBy   = "Terraform"
  }
}

resource "aws_kms_alias" "app_log_archive" {
  name          = "alias/app-log-archive-${local.env}"
  target_key_id = aws_kms_key.app_log_archive.key_id
}

# KMS key policy: allow root account full access + CloudWatch Logs service to use key for exports
resource "aws_kms_key_policy" "app_log_archive" {
  key_id = aws_kms_key.app_log_archive.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowRootAccountFullAccess"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid    = "AllowCloudWatchLogsServiceEncryption"
        Effect = "Allow"
        Principal = {
          Service = "logs.${var.aws_region}.amazonaws.com"
        }
        Action = [
          "kms:GenerateDataKey*",
          "kms:Decrypt"
        ]
        Resource = "*"
        Condition = {
          ArnLike = {
            "kms:EncryptionContext:aws:logs:arn" = "arn:aws:logs:${var.aws_region}:${data.aws_caller_identity.current.account_id}:*"
          }
        }
      }
    ]
  })
}

# Primary log archive bucket — WORM-protected, KMS-encrypted, fully private
# object_lock_enabled must be set at creation time and cannot be changed later
resource "aws_s3_bucket" "app_log_archive" {
  bucket              = "qhs-app-logs-archive-${local.env}"
  object_lock_enabled = true

  lifecycle {
    prevent_destroy = true
  }

  tags = {
    Name        = "qhs-app-logs-archive-${local.env}"
    Environment = local.env
    Application = "log-archive"
    Purpose     = "Long-term application log archival - HIPAA/CA-CMIA 7-year retention"
    ManagedBy   = "Terraform"
  }
}

# Block all public access — log archives must never be publicly accessible
resource "aws_s3_bucket_public_access_block" "app_log_archive" {
  bucket = aws_s3_bucket.app_log_archive.id

  block_public_acls       = true
  ignore_public_acls      = true
  block_public_policy     = true
  restrict_public_buckets = true
}

# SSE-KMS encryption with customer-managed key
resource "aws_s3_bucket_server_side_encryption_configuration" "app_log_archive" {
  bucket = aws_s3_bucket.app_log_archive.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.app_log_archive.arn
    }
    bucket_key_enabled = true
  }
}

# Versioning — required for integrity controls (HIPAA 45 CFR 164.312(c)(1))
resource "aws_s3_bucket_versioning" "app_log_archive" {
  bucket = aws_s3_bucket.app_log_archive.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Object Lock in Compliance Mode — no one (including root) can delete objects before retention expires
# 2555 days = 7 years, satisfying HIPAA (6yr) and California CMIA (7yr) — whichever is strictest
resource "aws_s3_bucket_object_lock_configuration" "app_log_archive" {
  bucket = aws_s3_bucket.app_log_archive.id

  rule {
    default_retention {
      mode = "COMPLIANCE"
      days = var.log_archive_retention_days
    }
  }
}

# Lifecycle: transition to cheaper storage tiers while WORM lock keeps objects intact
resource "aws_s3_bucket_lifecycle_configuration" "app_log_archive" {
  bucket = aws_s3_bucket.app_log_archive.id

  # Depend on versioning being enabled first
  depends_on = [aws_s3_bucket_versioning.app_log_archive]

  rule {
    id     = "log-archive-tiering"
    status = "Enabled"

    transition {
      days          = 30
      storage_class = "STANDARD_IA"
    }

    transition {
      days          = 90
      storage_class = "GLACIER_IR"
    }

    transition {
      days          = 365
      storage_class = "DEEP_ARCHIVE"
    }
  }
}

# Bucket policy: enforce KMS encryption on all writes, deny HTTP, allow CloudWatch Logs export service
resource "aws_s3_bucket_policy" "app_log_archive" {
  bucket = aws_s3_bucket.app_log_archive.id
  policy = data.aws_iam_policy_document.app_log_archive.json

  depends_on = [aws_s3_bucket_public_access_block.app_log_archive]
}

data "aws_iam_policy_document" "app_log_archive" {
  # Deny any PutObject not encrypted with our specific KMS key
  statement {
    sid    = "DenyNonKMSWrites"
    effect = "Deny"
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.app_log_archive.arn}/*"]
    condition {
      test     = "StringNotEquals"
      variable = "s3:x-amz-server-side-encryption-aws-kms-key-id"
      values   = [aws_kms_key.app_log_archive.arn]
    }
  }

  # Deny all unencrypted (non-TLS) transport
  statement {
    sid    = "DenyInsecureTransport"
    effect = "Deny"
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    actions = ["s3:*"]
    resources = [
      aws_s3_bucket.app_log_archive.arn,
      "${aws_s3_bucket.app_log_archive.arn}/*"
    ]
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }

  # Allow CloudWatch Logs service to call GetBucketAcl (required before export) and PutObject
  statement {
    sid    = "AllowCloudWatchLogsExport"
    effect = "Allow"
    principals {
      type        = "Service"
      identifiers = ["logs.${var.aws_region}.amazonaws.com"]
    }
    actions = [
      "s3:GetBucketAcl",
      "s3:PutObject"
    ]
    resources = [
      aws_s3_bucket.app_log_archive.arn,
      "${aws_s3_bucket.app_log_archive.arn}/*"
    ]
    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }
}

# Separate bucket for S3 server access logs (who accessed the archive — audit trail)
resource "aws_s3_bucket" "app_log_archive_access_logs" {
  bucket = "qhs-app-logs-access-logs-${local.env}"

  lifecycle {
    prevent_destroy = true
  }

  tags = {
    Name        = "qhs-app-logs-access-logs-${local.env}"
    Environment = local.env
    Application = "log-archive"
    Purpose     = "S3 server access logs for the app log archive bucket - HIPAA audit trail"
    ManagedBy   = "Terraform"
  }
}

resource "aws_s3_bucket_public_access_block" "app_log_archive_access_logs" {
  bucket                  = aws_s3_bucket.app_log_archive_access_logs.id
  block_public_acls       = true
  ignore_public_acls      = true
  block_public_policy     = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "app_log_archive_access_logs" {
  bucket = aws_s3_bucket.app_log_archive_access_logs.id

  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

# Enable server access logging on the archive bucket — writes access records to the access log bucket
resource "aws_s3_bucket_logging" "app_log_archive" {
  bucket        = aws_s3_bucket.app_log_archive.id
  target_bucket = aws_s3_bucket.app_log_archive_access_logs.id
  target_prefix = "access-logs/"
}

############################
## CloudWatch → S3 Export ##
## (Nightly Lambda)       ##
############################

# IAM role for the nightly log export Lambda
resource "aws_iam_role" "log_export_lambda" {
  name = "log-export-lambda-${local.env}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "lambda.amazonaws.com" }
    }]
  })

  tags = {
    Name        = "log-export-lambda-${local.env}"
    Environment = local.env
    Application = "log-archive"
    ManagedBy   = "Terraform"
  }
}

resource "aws_iam_role_policy" "log_export_lambda" {
  name = "log-export-lambda-policy"
  role = aws_iam_role.log_export_lambda.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowCloudWatchExportTasks"
        Effect = "Allow"
        Action = [
          "logs:CreateExportTask",
          "logs:DescribeExportTasks",
          "logs:DescribeLogGroups"
        ]
        Resource = "*"
      },
      {
        Sid    = "AllowS3WriteToArchive"
        Effect = "Allow"
        Action = [
          "s3:GetBucketAcl",
          "s3:PutObject"
        ]
        Resource = [
          aws_s3_bucket.app_log_archive.arn,
          "${aws_s3_bucket.app_log_archive.arn}/*"
        ]
      },
      {
        Sid    = "AllowKMSForArchiveBucket"
        Effect = "Allow"
        Action = [
          "kms:GenerateDataKey",
          "kms:Decrypt"
        ]
        Resource = aws_kms_key.app_log_archive.arn
      },
      {
        Sid    = "AllowCloudWatchLambdaLogs"
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "arn:aws:logs:${var.aws_region}:${data.aws_caller_identity.current.account_id}:log-group:/aws/lambda/log-export-to-s3-${local.env}:*"
      }
    ]
  })
}

# CloudWatch log group for the export Lambda itself (30-day retention)
resource "aws_cloudwatch_log_group" "log_export_lambda" {
  name              = "/aws/lambda/log-export-to-s3-${local.env}"
  retention_in_days = 30

  tags = {
    Name        = "log-export-lambda-logs-${local.env}"
    Environment = local.env
    Application = "log-archive"
    ManagedBy   = "Terraform"
  }
}

# The nightly export Lambda — exports yesterday's logs from each log group to S3
resource "aws_lambda_function" "log_export" {
  filename      = "${path.module}/lambda/log_export.zip"
  function_name = "log-export-to-s3-${local.env}"
  role          = aws_iam_role.log_export_lambda.arn
  handler       = "log_export.handler"
  runtime       = "python3.11"
  timeout       = 300 # 5 minutes — export tasks may take time to complete

  source_code_hash = filebase64sha256("${path.module}/lambda/log_export.zip")

  environment {
    variables = {
      ARCHIVE_BUCKET = aws_s3_bucket.app_log_archive.id
      LOG_GROUPS = jsonencode([
        "/ecs/coreapiupdatedprod",
        "/ecs/data-pipelines-python-Prod",
        "/aws/transfer-family/sftp-${local.env}"
      ])
    }
  }

  tags = {
    Name        = "log-export-to-s3-${local.env}"
    Environment = local.env
    Application = "log-archive"
    ManagedBy   = "Terraform"
  }

  depends_on = [
    aws_iam_role_policy.log_export_lambda,
    aws_cloudwatch_log_group.log_export_lambda
  ]
}

# EventBridge rule — fire nightly at 02:00 UTC (off-peak, after midnight ET)
resource "aws_cloudwatch_event_rule" "log_export_nightly" {
  name                = "log-export-nightly-${local.env}"
  description         = "Trigger nightly CloudWatch → S3 log export for HIPAA/CA CMIA compliance archival"
  schedule_expression = "cron(0 2 * * ? *)"

  tags = {
    Name        = "log-export-nightly-${local.env}"
    Environment = local.env
    Application = "log-archive"
    ManagedBy   = "Terraform"
  }
}

resource "aws_cloudwatch_event_target" "log_export_lambda" {
  rule      = aws_cloudwatch_event_rule.log_export_nightly.name
  target_id = "log-export-lambda"
  arn       = aws_lambda_function.log_export.arn
}

resource "aws_lambda_permission" "log_export_eventbridge" {
  statement_id  = "AllowEventBridgeInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.log_export.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.log_export_nightly.arn
}
