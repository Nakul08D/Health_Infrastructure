############################
## QA Shared Infrastructure ##
############################

locals {
  env = var.environment != null ? var.environment : "qa"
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

resource "aws_iam_role_policy_attachment" "ecs_exec_ssm" {
  role       = aws_iam_role.ecs_task_execution_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMReadOnlyAccess"
}

############################
## S3 Buckets (QA)        ##
############################

resource "aws_s3_bucket" "qhs_xfer_qa" {
  bucket = "qhs-xfer-qa"
}

resource "aws_s3_bucket_public_access_block" "qhs_xfer_qa" {
  bucket = aws_s3_bucket.qhs_xfer_qa.id

  block_public_acls       = true
  block_public_policy     = false
  ignore_public_acls      = true
  restrict_public_buckets = false
}

resource "aws_s3_bucket_server_side_encryption_configuration" "qhs_xfer_qa" {
  bucket = aws_s3_bucket.qhs_xfer_qa.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

# Versioning is required for S3 cross-region replication
resource "aws_s3_bucket_versioning" "qhs_xfer_qa" {
  bucket = aws_s3_bucket.qhs_xfer_qa.id

  versioning_configuration {
    status = "Enabled"
  }
}

data "aws_caller_identity" "current" {}

data "aws_iam_policy_document" "qhs_xfer_qa_public_pdf" {
  statement {
    sid    = "AllowRestrictedRolePutObject"
    effect = "Allow"

    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::529088256236:role/qhs-xfer-restricted-role"]
    }

    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.qhs_xfer_qa.arn}/*"]
  }

  statement {
    sid    = "AllowRestrictedRoleListBucket"
    effect = "Allow"

    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::529088256236:role/qhs-xfer-restricted-role"]
    }

    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.qhs_xfer_qa.arn]
  }

  statement {
    sid = "AllowPublicReadForCMSDirectory"

    principals {
      type        = "AWS"
      identifiers = ["*"]
    }

    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.qhs_xfer_qa.arn}/cms-provider-directory/CMS_Provider_Directory.pdf"]
  }

}

resource "aws_s3_bucket_policy" "qhs_xfer_qa_public_pdf" {
  bucket = aws_s3_bucket.qhs_xfer_qa.id
  policy = data.aws_iam_policy_document.qhs_xfer_qa_public_pdf.json
}

############################
## S3 Replication (QA→Dev) ##
## Copies reveleer input   ##
## files to dev B2BI bucket ##
############################

resource "aws_iam_role" "qhs_xfer_qa_replication" {
  name = "qhs-xfer-qa-replication-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "s3.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })

  tags = {
    Name        = "qhs-xfer-qa-replication-role"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

data "aws_iam_policy_document" "qhs_xfer_qa_replication" {
  statement {
    sid    = "AllowSourceBucketReplication"
    effect = "Allow"
    actions = [
      "s3:GetReplicationConfiguration",
      "s3:ListBucket",
    ]
    resources = [aws_s3_bucket.qhs_xfer_qa.arn]
  }

  statement {
    sid    = "AllowSourceObjectReplication"
    effect = "Allow"
    actions = [
      "s3:GetObjectVersionForReplication",
      "s3:GetObjectVersionAcl",
      "s3:GetObjectVersionTagging",
    ]
    resources = [
      "${aws_s3_bucket.qhs_xfer_qa.arn}/reveleer/inbound/837P/input/*",
      "${aws_s3_bucket.qhs_xfer_qa.arn}/reveleer/inbound/837I/input/*",
      "${aws_s3_bucket.qhs_xfer_qa.arn}/cigna/inbound/834/input/*",
      "${aws_s3_bucket.qhs_xfer_qa.arn}/avesis/inbound/834/input/*",
      "${aws_s3_bucket.qhs_xfer_qa.arn}/scripius/inbound/834/input/*",
      "${aws_s3_bucket.qhs_xfer_qa.arn}/reveleer/inbound/834/input/*",
    ]
  }

  statement {
    sid    = "AllowDestinationBucketWrite"
    effect = "Allow"
    actions = [
      "s3:ReplicateObject",
      "s3:ReplicateDelete",
      "s3:ReplicateTags",
    ]
    resources = [
      "arn:aws:s3:::qhs-xfer/reveleer/inbound/837P/input/*",
      "arn:aws:s3:::qhs-xfer/reveleer/inbound/837I/input/*",
      "arn:aws:s3:::qhs-xfer/cigna/inbound/834/input/*",
      "arn:aws:s3:::qhs-xfer/avesis/inbound/834/input/*",
      "arn:aws:s3:::qhs-xfer/scripius/inbound/834/input/*",
      "arn:aws:s3:::qhs-xfer/reveleer/inbound/834/input/*",
    ]
  }
}

resource "aws_iam_role_policy" "qhs_xfer_qa_replication" {
  name   = "qhs-xfer-qa-replication-policy"
  role   = aws_iam_role.qhs_xfer_qa_replication.id
  policy = data.aws_iam_policy_document.qhs_xfer_qa_replication.json
}

resource "aws_s3_bucket_replication_configuration" "qhs_xfer_qa_to_dev" {
  bucket = aws_s3_bucket.qhs_xfer_qa.id
  role   = aws_iam_role.qhs_xfer_qa_replication.arn

  rule {
    id       = "replicate-reveleer-837p-input-to-dev"
    status   = "Enabled"
    priority = 0

    filter {
      prefix = "reveleer/inbound/837P/input/"
    }

    destination {
      bucket        = "arn:aws:s3:::qhs-xfer"
      storage_class = "STANDARD"
    }

    delete_marker_replication {
      status = "Disabled"
    }
  }

  rule {
    id       = "replicate-reveleer-837i-input-to-dev"
    status   = "Enabled"
    priority = 1

    filter {
      prefix = "reveleer/inbound/837I/input/"
    }

    destination {
      bucket        = "arn:aws:s3:::qhs-xfer"
      storage_class = "STANDARD"
    }

    delete_marker_replication {
      status = "Disabled"
    }
  }

  rule {
    id       = "replicate-cigna-834-input-to-dev"
    status   = "Enabled"
    priority = 2

    filter {
      prefix = "cigna/inbound/834/input/"
    }

    destination {
      bucket        = "arn:aws:s3:::qhs-xfer"
      storage_class = "STANDARD"
    }

    delete_marker_replication {
      status = "Disabled"
    }
  }

  rule {
    id       = "replicate-avesis-834-input-to-dev"
    status   = "Enabled"
    priority = 3

    filter {
      prefix = "avesis/inbound/834/input/"
    }

    destination {
      bucket        = "arn:aws:s3:::qhs-xfer"
      storage_class = "STANDARD"
    }

    delete_marker_replication {
      status = "Disabled"
    }
  }

  rule {
    id       = "replicate-scripius-834-input-to-dev"
    status   = "Enabled"
    priority = 4

    filter {
      prefix = "scripius/inbound/834/input/"
    }

    destination {
      bucket        = "arn:aws:s3:::qhs-xfer"
      storage_class = "STANDARD"
    }

    delete_marker_replication {
      status = "Disabled"
    }
  }

  rule {
    id       = "replicate-reveleer-834-input-to-dev"
    status   = "Enabled"
    priority = 5

    filter {
      prefix = "reveleer/inbound/834/input/"
    }

    destination {
      bucket        = "arn:aws:s3:::qhs-xfer"
      storage_class = "STANDARD"
    }

    delete_marker_replication {
      status = "Disabled"
    }
  }

  depends_on = [aws_s3_bucket_versioning.qhs_xfer_qa]
}

resource "aws_s3_bucket" "qualexaqafiles" {
  bucket = "qualexaqafiles"
}

resource "aws_s3_bucket_public_access_block" "qualexaqafiles" {
  bucket = aws_s3_bucket.qualexaqafiles.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "qualexaqafiles" {
  bucket = aws_s3_bucket.qualexaqafiles.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

############################
## Secrets Manager (QA)   ##
############################

resource "aws_secretsmanager_secret" "smtp_config" {
  name        = "qualexa/${local.env}/smtp/office365/config"
  description = "SMTP configuration for Office 365 (Qualexa Healthcare) - QA environment"

  tags = {
    Name        = "smtp-config-office365-${local.env}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

resource "aws_secretsmanager_secret_version" "smtp_config" {
  secret_id     = aws_secretsmanager_secret.smtp_config.id
  secret_string = jsonencode(var.smtp_config)
}

resource "aws_secretsmanager_secret" "sftp_config" {
  name        = "qualexa/${local.env}/sftp/nations-benefits/config"
  description = "SFTP configuration for Nations Benefits - QA environment"

  tags = {
    Name        = "sftp-config-nations-benefits-${local.env}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

resource "aws_secretsmanager_secret_version" "sftp_config" {
  secret_id     = aws_secretsmanager_secret.sftp_config.id
  secret_string = jsonencode(var.sftp_config)
}

resource "aws_secretsmanager_secret" "greenback_health_sftp_config" {
  name        = "qualexa/sftp/greenback-health/config"
  description = "SFTP configuration for Greenback Health - QA environment"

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

resource "aws_secretsmanager_secret" "connecture_cms_key" {
  name                    = "connecture-cms-key"
  description             = "Connecture CMS key details - QA environment"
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

resource "aws_secretsmanager_secret" "zelis_test_sftp_config" {
  name        = "qualexa/sftp/zelis-test/config"
  description = "SFTP configuration for Zelis Test - contains username, password, host, and port"

  tags = {
    Name        = "sftp-config-zelis-test-${local.env}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

resource "aws_secretsmanager_secret_version" "zelis_test_sftp_config" {
  secret_id     = aws_secretsmanager_secret.zelis_test_sftp_config.id
  secret_string = jsonencode(var.zelis_test_sftp_config)
}

############################
## CoreAPI Job Runner     ##
## SQS Queue              ##
############################

resource "aws_sqs_queue" "coreapi_job_runner" {
  name                       = "QHSCOREAPIJOBRUNNER-QA"
  delay_seconds              = 0
  max_message_size           = 262144
  message_retention_seconds  = 1209600 # 14 days
  receive_wait_time_seconds  = 0
  visibility_timeout_seconds = 300

  tags = {
    Name        = "QHSCOREAPIJOBRUNNER-QA"
    Environment = local.env
    Project     = "data-pipelines-python"
    Purpose     = "Job runner queue for CoreAPI"
    ManagedBy   = "Terraform"
  }
}

resource "aws_sqs_queue" "coreapi_job_runner_dlq" {
  name                      = "QHSCOREAPIJOBRUNNER-QA-DLQ"
  delay_seconds             = 0
  max_message_size          = 262144
  message_retention_seconds = 1209600 # 14 days
  receive_wait_time_seconds = 0

  tags = {
    Name        = "QHSCOREAPIJOBRUNNER-QA-DLQ"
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
      values   = [aws_s3_bucket.qhs_xfer_qa.arn]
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
  name                       = "data-pipelines-python-queue-qa"
  delay_seconds              = 0
  max_message_size           = 262144
  message_retention_seconds  = 1209600 # 14 days
  receive_wait_time_seconds  = 0
  visibility_timeout_seconds = 300

  tags = {
    Name        = "data-pipelines-python-queue-qa"
    Environment = local.env
    Project     = "data-pipelines-python"
    Purpose     = "Main queue for data pipelines python processing"
    ManagedBy   = "Terraform"
  }
}

resource "aws_sqs_queue" "data_pipelines_python_dlq" {
  name                      = "data-pipelines-python-queue-qa-dlq"
  delay_seconds             = 0
  max_message_size          = 262144
  message_retention_seconds = 1209600 # 14 days
  receive_wait_time_seconds = 0

  tags = {
    Name        = "data-pipelines-python-queue-qa-dlq"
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
      values   = [aws_s3_bucket.qhs_xfer_qa.arn]
    }
  }
}

resource "aws_sqs_queue_policy" "data_pipelines_python" {
  queue_url = aws_sqs_queue.data_pipelines_python.id
  policy    = data.aws_iam_policy_document.data_pipelines_python_sqs_policy.json
}

############################
## S3 Event Notifications ##
## qhs-xfer-qa → SQS     ##
############################

resource "aws_s3_bucket_notification" "qhs_xfer_qa" {
  bucket = aws_s3_bucket.qhs_xfer_qa.id

  # Reveleer 834 output → CoreAPI Job Runner queue
  queue {
    id            = "reveleer-834-output"
    queue_arn     = aws_sqs_queue.coreapi_job_runner.arn
    events        = ["s3:ObjectCreated:*"]
    filter_prefix = "reveleer/inbound/834/output/"
  }

  # Cigna 834 output → Data Pipelines Python queue
  queue {
    id            = "cigna-834-output"
    queue_arn     = aws_sqs_queue.data_pipelines_python.arn
    events        = ["s3:ObjectCreated:*"]
    filter_prefix = "cigna/inbound/834/output/"
  }

  # Avesis 834 output → Data Pipelines Python queue
  queue {
    id            = "avesis-834-output"
    queue_arn     = aws_sqs_queue.data_pipelines_python.arn
    events        = ["s3:ObjectCreated:*"]
    filter_prefix = "avesis/inbound/834/output/"
  }

  # Scripius 834 output → Data Pipelines Python queue
  queue {
    id            = "scripius-834-output"
    queue_arn     = aws_sqs_queue.data_pipelines_python.arn
    events        = ["s3:ObjectCreated:*"]
    filter_prefix = "scripius/inbound/834/output/"
  }

  # Reveleer 837P output → Data Pipelines Python queue
  queue {
    id            = "reveleer-837p-output"
    queue_arn     = aws_sqs_queue.data_pipelines_python.arn
    events        = ["s3:ObjectCreated:*"]
    filter_prefix = "reveleer/inbound/837P/output/"
  }

  # Reveleer 837I output → Data Pipelines Python queue
  queue {
    id            = "reveleer-837i-output"
    queue_arn     = aws_sqs_queue.data_pipelines_python.arn
    events        = ["s3:ObjectCreated:*"]
    filter_prefix = "reveleer/inbound/837I/output/"
  }

  depends_on = [
    aws_sqs_queue_policy.coreapi_job_runner,
    aws_sqs_queue_policy.data_pipelines_python,
  ]
}

