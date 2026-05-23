############################
## NAT Gateway (Shared)   ##
############################

locals {
  env = var.environment != null ? var.environment : "dev"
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
    ManagedBy   = "terraform"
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
    ManagedBy   = "terraform"
  }
}

resource "aws_route_table" "private" {
  count  = var.enable_networking ? 1 : 0
  vpc_id = var.vpc_id

  tags = {
    Name        = "rt-private-${local.env}"
    Environment = local.env
    ManagedBy   = "terraform"
  }
}

resource "aws_route" "private_default" {
  count                  = var.enable_networking ? 1 : 0
  route_table_id         = aws_route_table.private[0].id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.shared[0].id
}

resource "aws_route_table_association" "private_assoc" {
  for_each       = var.enable_associations && var.enable_networking ? aws_subnet.private : {}
  subnet_id      = each.value.id
  route_table_id = aws_route_table.private[0].id
}

############################
## S3 Buckets (Shared)    ##
############################

resource "aws_s3_bucket" "avesis_edi_dev" {
  bucket = "avesis-edi-dev"
}

resource "aws_s3_bucket_public_access_block" "avesis_edi_dev" {
  bucket = aws_s3_bucket.avesis_edi_dev.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "avesis_edi_dev" {
  bucket = aws_s3_bucket.avesis_edi_dev.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket" "edifilesdev" {
  bucket = "edifilesdev"
}

resource "aws_s3_bucket_public_access_block" "edifilesdev" {
  bucket = aws_s3_bucket.edifilesdev.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "edifilesdev" {
  bucket = aws_s3_bucket.edifilesdev.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket" "qhs_xfer" {
  bucket = "qhs-xfer"
}

resource "aws_s3_bucket_public_access_block" "qhs_xfer" {
  bucket = aws_s3_bucket.qhs_xfer.id

  block_public_acls       = true
  block_public_policy     = false
  ignore_public_acls      = true
  restrict_public_buckets = false
}

# Allow bucket policies while still blocking ACL-based exposure at the account level.
resource "aws_s3_account_public_access_block" "dev" {
  block_public_acls       = true
  ignore_public_acls      = true
  block_public_policy     = false
  restrict_public_buckets = false
}

resource "aws_s3_bucket_server_side_encryption_configuration" "qhs_xfer" {
  bucket = aws_s3_bucket.qhs_xfer.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

# Versioning is required for S3 cross-region replication
resource "aws_s3_bucket_versioning" "qhs_xfer" {
  bucket = aws_s3_bucket.qhs_xfer.id

  versioning_configuration {
    status = "Enabled"
  }
}

data "aws_caller_identity" "current" {}

data "aws_iam_policy_document" "qhs_xfer_public_pdf" {
  statement {
    sid    = "AllowRestrictedRolePutObject"
    effect = "Allow"

    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::529088256236:role/qhs-xfer-restricted-role"]
    }

    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.qhs_xfer.arn}/*"]
  }

  statement {
    sid    = "AllowRestrictedRoleListBucket"
    effect = "Allow"

    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::529088256236:role/qhs-xfer-restricted-role"]
    }

    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.qhs_xfer.arn]
  }

  statement {
    sid = "AllowPublicReadForCMSDirectory"

    principals {
      type        = "AWS"
      identifiers = ["*"]
    }

    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.qhs_xfer.arn}/cms-provider-directory/CMS_Provider_Directory.pdf"]
  }

  # B2BI service permissions for Reveleer EDI processing (837P + 837I)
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
      "${aws_s3_bucket.qhs_xfer.arn}/reveleer/inbound/837P/input/*",
      "${aws_s3_bucket.qhs_xfer.arn}/reveleer/inbound/837I/input/*",
    ]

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
      "${aws_s3_bucket.qhs_xfer.arn}/reveleer/inbound/837P/output/*",
      "${aws_s3_bucket.qhs_xfer.arn}/reveleer/inbound/837P/failed/*",
      "${aws_s3_bucket.qhs_xfer.arn}/reveleer/inbound/837I/output/*",
      "${aws_s3_bucket.qhs_xfer.arn}/reveleer/inbound/837I/failed/*",
    ]

  }

  # B2BI service permissions for PAPA EDI processing (837P)
  statement {
    sid    = "AllowB2BiReadInputPapa837P"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["b2bi.amazonaws.com"]
    }

    actions = [
      "s3:GetObject",
      "s3:GetObjectAttributes",
    ]

    resources = ["${aws_s3_bucket.qhs_xfer.arn}/papa/inbound/837P/input/*"]
  }

  statement {
    sid    = "AllowB2BiWriteOutputPapa837P"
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
      "${aws_s3_bucket.qhs_xfer.arn}/papa/inbound/837P/output/*",
      "${aws_s3_bucket.qhs_xfer.arn}/papa/inbound/837P/failed/*",
    ]
  }

  # B2BI service permissions for Cigna EDI processing (834)
  statement {
    sid    = "AllowB2BiReadInput834"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["b2bi.amazonaws.com"]
    }

    actions = [
      "s3:GetObject",
      "s3:GetObjectAttributes",
    ]

    resources = ["${aws_s3_bucket.qhs_xfer.arn}/cigna/inbound/834/input/*"]
  }

  statement {
    sid    = "AllowB2BiWriteOutput834"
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
      "${aws_s3_bucket.qhs_xfer.arn}/cigna/inbound/834/output/*",
      "${aws_s3_bucket.qhs_xfer.arn}/cigna/inbound/834/failed/*",
    ]
  }

  # B2BI service permissions for Avesis EDI processing (834)
  statement {
    sid    = "AllowB2BIAvesis834ReadInput"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["b2bi.amazonaws.com"]
    }

    actions = [
      "s3:GetObject",
      "s3:GetObjectAttributes",
    ]

    resources = ["${aws_s3_bucket.qhs_xfer.arn}/avesis/inbound/834/input/*"]
  }

  statement {
    sid    = "AllowB2BIAvesis834WriteOutput"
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
      "${aws_s3_bucket.qhs_xfer.arn}/avesis/inbound/834/output/*",
      "${aws_s3_bucket.qhs_xfer.arn}/avesis/inbound/834/failed/*",
    ]
  }

  # B2BI service permissions for Scripius EDI processing (834)
  statement {
    sid    = "AllowB2BIScripius834ReadInput"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["b2bi.amazonaws.com"]
    }

    actions = [
      "s3:GetObject",
      "s3:GetObjectAttributes",
    ]

    resources = ["${aws_s3_bucket.qhs_xfer.arn}/scripius/inbound/834/input/*"]
  }

  statement {
    sid    = "AllowB2BIScripius834WriteOutput"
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
      "${aws_s3_bucket.qhs_xfer.arn}/scripius/inbound/834/output/*",
      "${aws_s3_bucket.qhs_xfer.arn}/scripius/inbound/834/failed/*",
    ]
  }

  # B2BI service permissions for Reveleer EDI processing (834)
  statement {
    sid    = "AllowB2BIReveleer834ReadInput"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["b2bi.amazonaws.com"]
    }

    actions = [
      "s3:GetObject",
      "s3:GetObjectAttributes",
    ]

    resources = ["${aws_s3_bucket.qhs_xfer.arn}/reveleer/inbound/834/input/*"]
  }

  statement {
    sid    = "AllowB2BIReveleer834WriteOutput"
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
      "${aws_s3_bucket.qhs_xfer.arn}/reveleer/inbound/834/output/*",
      "${aws_s3_bucket.qhs_xfer.arn}/reveleer/inbound/834/failed/*",
    ]
  }

}

resource "aws_s3_bucket_policy" "qhs_xfer_public_pdf" {
  bucket = aws_s3_bucket.qhs_xfer.id
  policy = data.aws_iam_policy_document.qhs_xfer_public_pdf.json
}

############################
## S3 Replication (Dev→QA) ##
## Copies B2BI output back ##
## to QA bucket            ##
############################

resource "aws_iam_role" "qhs_xfer_replication" {
  name = "qhs-xfer-replication-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "s3.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })

  tags = {
    Name        = "qhs-xfer-replication-role"
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}

data "aws_iam_policy_document" "qhs_xfer_replication" {
  statement {
    sid    = "AllowSourceBucketReplication"
    effect = "Allow"
    actions = [
      "s3:GetReplicationConfiguration",
      "s3:ListBucket",
    ]
    resources = [aws_s3_bucket.qhs_xfer.arn]
  }

  statement {
    sid    = "AllowSourceObjectReplication"
    effect = "Allow"
    actions = [
      "s3:GetObjectVersion",
      "s3:GetObjectVersionForReplication",
      "s3:GetObjectVersionAcl",
      "s3:GetObjectVersionTagging",
    ]
    resources = [
      "${aws_s3_bucket.qhs_xfer.arn}/reveleer/inbound/837P/output/*",
      "${aws_s3_bucket.qhs_xfer.arn}/reveleer/inbound/837P/failed/*",
      "${aws_s3_bucket.qhs_xfer.arn}/reveleer/inbound/837I/output/*",
      "${aws_s3_bucket.qhs_xfer.arn}/reveleer/inbound/837I/failed/*",
      "${aws_s3_bucket.qhs_xfer.arn}/cigna/inbound/834/output/*",
      "${aws_s3_bucket.qhs_xfer.arn}/cigna/inbound/834/failed/*",
      "${aws_s3_bucket.qhs_xfer.arn}/avesis/inbound/834/output/*",
      "${aws_s3_bucket.qhs_xfer.arn}/avesis/inbound/834/failed/*",
      "${aws_s3_bucket.qhs_xfer.arn}/scripius/inbound/834/output/*",
      "${aws_s3_bucket.qhs_xfer.arn}/scripius/inbound/834/failed/*",
      "${aws_s3_bucket.qhs_xfer.arn}/reveleer/inbound/834/output/*",
      "${aws_s3_bucket.qhs_xfer.arn}/reveleer/inbound/834/failed/*",
    ]
  }

  statement {
    sid    = "AllowDestinationBucketWrite"
    effect = "Allow"
    actions = [
      "s3:ReplicateObject",
      "s3:ReplicateDelete",
      "s3:ReplicateTags",
      "s3:ObjectOwnerOverrideToBucketOwner",
    ]
    resources = [
      "arn:aws:s3:::qhs-xfer-qa/reveleer/inbound/837P/output/*",
      "arn:aws:s3:::qhs-xfer-qa/reveleer/inbound/837P/failed/*",
      "arn:aws:s3:::qhs-xfer-qa/reveleer/inbound/837I/output/*",
      "arn:aws:s3:::qhs-xfer-qa/reveleer/inbound/837I/failed/*",
      "arn:aws:s3:::qhs-xfer-qa/cigna/inbound/834/output/*",
      "arn:aws:s3:::qhs-xfer-qa/cigna/inbound/834/failed/*",
      "arn:aws:s3:::qhs-xfer-qa/avesis/inbound/834/output/*",
      "arn:aws:s3:::qhs-xfer-qa/avesis/inbound/834/failed/*",
      "arn:aws:s3:::qhs-xfer-qa/scripius/inbound/834/output/*",
      "arn:aws:s3:::qhs-xfer-qa/scripius/inbound/834/failed/*",
      "arn:aws:s3:::qhs-xfer-qa/reveleer/inbound/834/output/*",
      "arn:aws:s3:::qhs-xfer-qa/reveleer/inbound/834/failed/*",
    ]
  }
}

resource "aws_iam_role_policy" "qhs_xfer_replication" {
  name   = "qhs-xfer-replication-policy"
  role   = aws_iam_role.qhs_xfer_replication.id
  policy = data.aws_iam_policy_document.qhs_xfer_replication.json
}

resource "aws_s3_bucket_replication_configuration" "qhs_xfer_to_qa" {
  bucket = aws_s3_bucket.qhs_xfer.id
  role   = aws_iam_role.qhs_xfer_replication.arn

  rule {
    id       = "replicate-reveleer-837p-output-to-qa"
    status   = "Enabled"
    priority = 0

    filter {
      prefix = "reveleer/inbound/837P/output/"
    }

    destination {
      bucket        = "arn:aws:s3:::qhs-xfer-qa"
      storage_class = "STANDARD"
    }

    delete_marker_replication {
      status = "Disabled"
    }
  }

  rule {
    id       = "replicate-reveleer-837p-failed-to-qa"
    status   = "Enabled"
    priority = 1

    filter {
      prefix = "reveleer/inbound/837P/failed/"
    }

    destination {
      bucket        = "arn:aws:s3:::qhs-xfer-qa"
      storage_class = "STANDARD"
    }

    delete_marker_replication {
      status = "Disabled"
    }
  }

  rule {
    id       = "replicate-reveleer-837i-output-to-qa"
    status   = "Enabled"
    priority = 2

    filter {
      prefix = "reveleer/inbound/837I/output/"
    }

    destination {
      bucket        = "arn:aws:s3:::qhs-xfer-qa"
      storage_class = "STANDARD"
    }

    delete_marker_replication {
      status = "Disabled"
    }
  }

  rule {
    id       = "replicate-reveleer-837i-failed-to-qa"
    status   = "Enabled"
    priority = 3

    filter {
      prefix = "reveleer/inbound/837I/failed/"
    }

    destination {
      bucket        = "arn:aws:s3:::qhs-xfer-qa"
      storage_class = "STANDARD"
    }

    delete_marker_replication {
      status = "Disabled"
    }
  }

  rule {
    id       = "cigna-834-output"
    status   = "Enabled"
    priority = 4

    filter {
      prefix = "cigna/inbound/834/output/"
    }

    destination {
      bucket        = "arn:aws:s3:::qhs-xfer-qa"
      storage_class = "STANDARD"
    }

    delete_marker_replication {
      status = "Enabled"
    }
  }

  rule {
    id       = "cigna-834-failed"
    status   = "Enabled"
    priority = 5

    filter {
      prefix = "cigna/inbound/834/failed/"
    }

    destination {
      bucket        = "arn:aws:s3:::qhs-xfer-qa"
      storage_class = "STANDARD"
    }

    delete_marker_replication {
      status = "Enabled"
    }
  }

  rule {
    id       = "avesis-834-output"
    status   = "Enabled"
    priority = 6

    filter {
      prefix = "avesis/inbound/834/output/"
    }

    destination {
      bucket        = "arn:aws:s3:::qhs-xfer-qa"
      storage_class = "STANDARD"
    }

    delete_marker_replication {
      status = "Enabled"
    }
  }

  rule {
    id       = "avesis-834-failed"
    status   = "Enabled"
    priority = 7

    filter {
      prefix = "avesis/inbound/834/failed/"
    }

    destination {
      bucket        = "arn:aws:s3:::qhs-xfer-qa"
      storage_class = "STANDARD"
    }

    delete_marker_replication {
      status = "Enabled"
    }
  }

  rule {
    id       = "scripius-834-output"
    status   = "Enabled"
    priority = 8

    filter {
      prefix = "scripius/inbound/834/output/"
    }

    destination {
      bucket        = "arn:aws:s3:::qhs-xfer-qa"
      storage_class = "STANDARD"
    }

    delete_marker_replication {
      status = "Enabled"
    }
  }

  rule {
    id       = "scripius-834-failed"
    status   = "Enabled"
    priority = 9

    filter {
      prefix = "scripius/inbound/834/failed/"
    }

    destination {
      bucket        = "arn:aws:s3:::qhs-xfer-qa"
      storage_class = "STANDARD"
    }

    delete_marker_replication {
      status = "Enabled"
    }
  }

  rule {
    id       = "reveleer-834-output"
    status   = "Enabled"
    priority = 10

    filter {
      prefix = "reveleer/inbound/834/output/"
    }

    destination {
      bucket        = "arn:aws:s3:::qhs-xfer-qa"
      storage_class = "STANDARD"
    }

    delete_marker_replication {
      status = "Enabled"
    }
  }

  rule {
    id       = "reveleer-834-failed"
    status   = "Enabled"
    priority = 11

    filter {
      prefix = "reveleer/inbound/834/failed/"
    }

    destination {
      bucket        = "arn:aws:s3:::qhs-xfer-qa"
      storage_class = "STANDARD"
    }

    delete_marker_replication {
      status = "Enabled"
    }
  }

  depends_on = [aws_s3_bucket_versioning.qhs_xfer]
}

############################
## SQS Queue Policy       ##
############################

data "aws_sqs_queue" "coreapi_job_runner" {
  name = "QHSCOREAPIJOBRUNNER"
}

data "aws_iam_policy_document" "coreapi_job_runner_sqs_policy" {
  statement {
    sid    = "AllowS3ToSendNotifications"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["s3.amazonaws.com"]
    }

    actions   = ["sqs:SendMessage"]
    resources = [data.aws_sqs_queue.coreapi_job_runner.arn]

    condition {
      test     = "ArnEquals"
      variable = "aws:SourceArn"
      values   = [aws_s3_bucket.qhs_xfer.arn]
    }
  }
}

resource "aws_sqs_queue_policy" "coreapi_job_runner" {
  queue_url = data.aws_sqs_queue.coreapi_job_runner.id
  policy    = data.aws_iam_policy_document.coreapi_job_runner_sqs_policy.json
}

resource "aws_s3_bucket" "qualexa_cotiviti" {
  bucket   = "qualexa-cotiviti"
  provider = aws.us_west_1
}

resource "aws_s3_bucket_public_access_block" "qualexa_cotiviti" {
  bucket   = aws_s3_bucket.qualexa_cotiviti.id
  provider = aws.us_west_1

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "qualexa_cotiviti" {
  bucket   = aws_s3_bucket.qualexa_cotiviti.id
  provider = aws.us_west_1

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket" "qualexadevfiles" {
  bucket = "qualexadevfiles"
}

resource "aws_s3_bucket_public_access_block" "qualexadevfiles" {
  bucket = aws_s3_bucket.qualexadevfiles.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "qualexadevfiles" {
  bucket = aws_s3_bucket.qualexadevfiles.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket" "terraform_state_bucket_dev1925" {
  bucket = "terraform-state-bucket-dev1925"
}

resource "aws_s3_bucket_public_access_block" "terraform_state_bucket_dev1925" {
  bucket = aws_s3_bucket.terraform_state_bucket_dev1925.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "terraform_state_bucket_dev1925" {
  bucket = aws_s3_bucket.terraform_state_bucket_dev1925.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = false
  }
}

resource "aws_s3_bucket_versioning" "terraform_state_bucket_dev1925" {
  bucket = aws_s3_bucket.terraform_state_bucket_dev1925.id
  versioning_configuration {
    status = "Enabled"
  }
}

############################
## RDS Databases (Shared) ##
############################

resource "aws_db_instance" "core_dev" {
  identifier              = "core-dev"
  engine                  = "postgres"
  engine_version          = "16.6"
  db_name                 = "coreapidev"
  instance_class          = "db.t3.medium"
  allocated_storage       = 200
  max_allocated_storage   = 1000
  storage_type            = "gp2"
  publicly_accessible     = true
  deletion_protection     = true
  backup_retention_period = 7
  vpc_security_group_ids  = ["sg-078699adcd54c00e3"]
  storage_encrypted       = true
  kms_key_id              = "arn:aws:kms:us-east-2:529088256236:key/c92441bf-9795-4012-92d5-261c20761184"
  skip_final_snapshot     = true
}

resource "aws_db_instance" "qualexa_dev_db" {
  identifier                   = "qualexa-dev-db"
  engine                       = "postgres"
  engine_version               = "17.4"
  db_name                      = "QualexaDB"
  instance_class               = "db.t3.medium"
  allocated_storage            = 20
  max_allocated_storage        = 1000
  storage_type                 = "gp3"
  iops                         = 3000
  storage_throughput           = 125
  publicly_accessible          = true
  deletion_protection          = false
  backup_retention_period      = 7
  vpc_security_group_ids       = ["sg-078699adcd54c00e3"]
  performance_insights_enabled = true
  monitoring_interval          = 60
  monitoring_role_arn          = "arn:aws:iam::529088256236:role/rds-monitoring-role"
  storage_encrypted            = true
  kms_key_id                   = "arn:aws:kms:us-east-2:529088256236:key/c92441bf-9795-4012-92d5-261c20761184"
  skip_final_snapshot          = true
}

############################
## Secrets Manager        ##
############################

resource "aws_secretsmanager_secret" "smtp_config" {
  name        = "qualexa/${local.env}/smtp/office365/config"
  description = "SMTP configuration for Office 365 (Qualexa Healthcare) - contains username, password, host, and port"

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
  description = "SFTP configuration for Nations Benefits - contains username, password, host, and port"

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

# AMPS - Secret already exists in AWS as "advancepricing-cred" - skipping to avoid duplicate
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

# Avesis - Secret already exists in AWS as "Avesis-sftp-cred" - skipping to avoid duplicate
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

# CapitalRx - Secret already exists in AWS as "capitalrx-sftp-cred" - skipping to avoid duplicate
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

# Cervey - Secret already exists in AWS as "cervey-sftp-cred" - skipping to avoid duplicate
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

# Medwatch - Secret already exists in AWS as "medwatch-sftp-cred" - skipping to avoid duplicate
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

# Scripius Elig - Secret already exists in AWS as "Scripius-Elig-Cred" - skipping to avoid duplicate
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
## AWS Managed Grafana     ##
############################

resource "aws_iam_role" "grafana_workspace_role" {
  count = var.enable_grafana ? 1 : 0

  name = "${var.grafana_workspace_name}-workspace-role-${local.env}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Principal = { Service = "grafana.amazonaws.com" }
        Action    = "sts:AssumeRole"
      }
    ]
  })

  tags = {
    Name        = "${var.grafana_workspace_name}-workspace-role-${local.env}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

resource "aws_iam_role_policy_attachment" "grafana_workspace_cloudwatch" {
  count = var.enable_grafana ? 1 : 0

  role       = aws_iam_role.grafana_workspace_role[0].name
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchReadOnlyAccess"
}

resource "aws_iam_role_policy_attachment" "grafana_workspace_xray" {
  count = var.enable_grafana ? 1 : 0

  role       = aws_iam_role.grafana_workspace_role[0].name
  policy_arn = "arn:aws:iam::aws:policy/AWSXrayReadOnlyAccess"
}

resource "aws_grafana_workspace" "shared" {
  count = var.enable_grafana ? 1 : 0

  name                     = var.grafana_workspace_name
  description              = var.grafana_workspace_description
  account_access_type      = var.grafana_account_access_type
  authentication_providers = var.grafana_authentication_providers
  permission_type          = var.grafana_permission_type
  data_sources             = var.grafana_data_sources
  role_arn                 = aws_iam_role.grafana_workspace_role[0].arn

  tags = {
    Name        = "${var.grafana_workspace_name}-${local.env}"
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}

resource "aws_grafana_workspace_saml_configuration" "shared" {
  count = var.enable_grafana ? 1 : 0

  workspace_id            = aws_grafana_workspace.shared[0].id
  idp_metadata_url        = "https://keymaster-dev.qualexahealthcare.com/realms/master/protocol/saml/descriptor"
  admin_role_values       = ["Admin", "grafana-admin"]
  editor_role_values      = ["Editor", "grafana-editor"]
  email_assertion         = "email"
  login_assertion         = "username"
  name_assertion          = "displayName"
  role_assertion          = "GrafanaRole"
  login_validity_duration = 1440
}
