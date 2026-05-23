output "nat_gateway_id" {
  description = "ID of the created NAT gateway"
  value       = var.enable_networking ? aws_nat_gateway.shared[0].id : null
}

output "nat_gateway_public_ip" {
  description = "Public IP of the NAT gateway"
  value       = data.aws_eip.nat.public_ip
}

output "private_subnet_ids" {
  description = "IDs of the created private subnets"
  value       = [for s in aws_subnet.private : s.id]
}

output "private_route_table_id" {
  description = "ID of the private route table"
  value       = var.enable_networking ? aws_route_table.private[0].id : null
}

output "ecs_task_execution_role_arn" {
  description = "ARN of the shared ECS task execution role"
  value       = aws_iam_role.ecs_task_execution_role.arn
}

output "ecs_task_execution_role_name" {
  description = "Name of the shared ECS task execution role"
  value       = aws_iam_role.ecs_task_execution_role.name
}

############################
## S3 Bucket Outputs      ##
############################

output "qhs_xfer_prod_bucket_id" {
  description = "ID of the qhs-xfer-prod S3 bucket"
  value       = aws_s3_bucket.qhs_xfer_prod.id
}

output "qhs_xfer_prod_bucket_arn" {
  description = "ARN of the qhs-xfer-prod S3 bucket"
  value       = aws_s3_bucket.qhs_xfer_prod.arn
}

output "qhs_xfer_prod_bucket_domain_name" {
  description = "Domain name of the qhs-xfer-prod S3 bucket"
  value       = aws_s3_bucket.qhs_xfer_prod.bucket_domain_name
}

output "qhs_xfer_prod_cms_directory_url" {
  description = "Public URL prefix for accessing files in cms-provider-directory"
  value       = "https://${aws_s3_bucket.qhs_xfer_prod.bucket_regional_domain_name}/cms-provider-directory/"
}

output "coreapi_job_runner_queue_url" {
  description = "URL of the CoreAPI job runner SQS queue"
  value       = aws_sqs_queue.coreapi_job_runner.url
}

output "coreapi_job_runner_queue_arn" {
  description = "ARN of the CoreAPI job runner SQS queue"
  value       = aws_sqs_queue.coreapi_job_runner.arn
}

output "coreapi_job_runner_queue_name" {
  description = "Name of the CoreAPI job runner SQS queue"
  value       = aws_sqs_queue.coreapi_job_runner.name
}

output "coreapi_job_runner_dlq_url" {
  description = "URL of the CoreAPI job runner dead letter queue"
  value       = aws_sqs_queue.coreapi_job_runner_dlq.url
}

output "coreapi_job_runner_dlq_arn" {
  description = "ARN of the CoreAPI job runner dead letter queue"
  value       = aws_sqs_queue.coreapi_job_runner_dlq.arn
}

############################
## Data Pipelines Python  ##
## Queue Outputs          ##
############################

output "data_pipelines_python_queue_url" {
  description = "URL of the data pipelines python SQS queue"
  value       = aws_sqs_queue.data_pipelines_python.url
}

output "data_pipelines_python_queue_arn" {
  description = "ARN of the data pipelines python SQS queue"
  value       = aws_sqs_queue.data_pipelines_python.arn
}

output "data_pipelines_python_queue_name" {
  description = "Name of the data pipelines python SQS queue"
  value       = aws_sqs_queue.data_pipelines_python.name
}

output "data_pipelines_python_dlq_url" {
  description = "URL of the data pipelines python dead letter queue"
  value       = aws_sqs_queue.data_pipelines_python_dlq.url
}

output "data_pipelines_python_dlq_arn" {
  description = "ARN of the data pipelines python dead letter queue"
  value       = aws_sqs_queue.data_pipelines_python_dlq.arn
}
############################
## Transfer Family Outputs##
############################

output "transfer_family_server_id" {
  description = "The ID of the AWS Transfer Family SFTP server"
  value       = try(aws_transfer_server.sftp[0].id, null)
}

output "transfer_family_server_arn" {
  description = "The ARN of the AWS Transfer Family SFTP server"
  value       = try(aws_transfer_server.sftp[0].arn, null)
}

output "transfer_family_endpoint" {
  description = "The endpoint of the AWS Transfer Family SFTP server"
  value       = try(aws_transfer_server.sftp[0].endpoint, null)
}

output "transfer_family_endpoint_type" {
  description = "The type of endpoint (VPC or PUBLIC)"
  value       = try(aws_transfer_server.sftp[0].endpoint_type, null)
}

output "transfer_family_sftp_hostname" {
  description = "SFTP hostname for partner access"
  value       = try(aws_transfer_server.sftp[0].endpoint, null)
}

output "transfer_family_s3_bucket" {
  description = "The S3 bucket accessible via this SFTP endpoint"
  value       = try(aws_s3_bucket.qhs_xfer_prod.id, null)
}

output "transfer_family_iam_role_arn" {
  description = "ARN of the IAM role used by Transfer Family to access S3"
  value       = try(aws_iam_role.transfer_family_role[0].arn, null)
}

output "transfer_family_cloudwatch_log_group" {
  description = "CloudWatch Log Group for Transfer Family SFTP activity logs"
  value       = try(aws_cloudwatch_log_group.transfer_family[0].name, null)
}
############################
## Transfer Family SFTP    ##
## Users Outputs           ##
############################

output "transfer_family_qualexa_staff_username" {
  description = "SFTP username for qualexa-staff user (via Cognito)"
  value       = try(aws_cognito_user.qualexa_staff[0].username, null)
}

output "transfer_family_qualexa_staff_home_directory" {
  description = "Home directory for qualexa-staff SFTP user (stored in Cognito custom attributes)"
  value       = try(aws_cognito_user.qualexa_staff[0].attributes["custom:home_directory"], "/${try(aws_s3_bucket.qhs_xfer_prod.id, null)}")
}

output "transfer_family_qualexa_staff_role_arn" {
  description = "IAM role ARN for qualexa-staff SFTP user"
  value       = try(aws_iam_role.transfer_family_qualexa_staff[0].arn, null)
}

############################
## Transfer Family         ##
## Authentication Outputs  ##
############################

output "transfer_family_cognito_user_pool_id" {
  description = "Cognito User Pool ID for password-based SFTP authentication"
  value       = try(aws_cognito_user_pool.sftp_users[0].id, null)
}

output "transfer_family_lambda_function_name" {
  description = "Lambda function name for custom identity provider"
  value       = try(aws_lambda_function.transfer_family_auth[0].function_name, null)
}

output "transfer_family_qualexa_staff_cognito_username" {
  description = "Cognito username for qualexa-staff (used with password auth)"
  value       = try(aws_cognito_user.qualexa_staff[0].username, null)
}

############################
## App Log Archive Outputs##
############################

output "app_log_archive_bucket_id" {
  description = "ID of the HIPAA-compliant app log archive S3 bucket"
  value       = aws_s3_bucket.app_log_archive.id
}

output "app_log_archive_bucket_arn" {
  description = "ARN of the HIPAA-compliant app log archive S3 bucket"
  value       = aws_s3_bucket.app_log_archive.arn
}

output "app_log_archive_kms_key_arn" {
  description = "ARN of the KMS key encrypting the app log archive bucket"
  value       = aws_kms_key.app_log_archive.arn
}

output "app_log_archive_kms_key_id" {
  description = "ID of the KMS key encrypting the app log archive bucket"
  value       = aws_kms_key.app_log_archive.key_id
}

output "log_export_lambda_function_name" {
  description = "Name of the nightly CloudWatch-to-S3 log export Lambda"
  value       = aws_lambda_function.log_export.function_name
}

output "log_export_lambda_function_arn" {
  description = "ARN of the nightly CloudWatch-to-S3 log export Lambda"
  value       = aws_lambda_function.log_export.arn
}
