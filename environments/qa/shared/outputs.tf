output "ecs_task_execution_role_arn" {
  description = "ARN of the ECS task execution role"
  value       = aws_iam_role.ecs_task_execution_role.arn
}

output "ecs_task_execution_role_name" {
  description = "Name of the ECS task execution role"
  value       = aws_iam_role.ecs_task_execution_role.name
}

output "qhs_xfer_qa_bucket_arn" {
  description = "ARN of the QHS transfer bucket for QA"
  value       = aws_s3_bucket.qhs_xfer_qa.arn
}

output "qhs_xfer_qa_bucket_name" {
  description = "Name of the QHS transfer bucket for QA"
  value       = aws_s3_bucket.qhs_xfer_qa.id
}

output "qualexaqafiles_bucket_arn" {
  description = "ARN of the Qualexa QA files bucket"
  value       = aws_s3_bucket.qualexaqafiles.arn
}

output "qualexaqafiles_bucket_name" {
  description = "Name of the Qualexa QA files bucket"
  value       = aws_s3_bucket.qualexaqafiles.id
}

output "smtp_secret_arn" {
  description = "ARN of the SMTP configuration secret"
  value       = aws_secretsmanager_secret.smtp_config.arn
}

output "sftp_secret_arn" {
  description = "ARN of the SFTP configuration secret"
  value       = aws_secretsmanager_secret.sftp_config.arn
}

output "connecture_cms_key_secret_arn" {
  description = "ARN of the Connecture CMS key secret"
  value       = aws_secretsmanager_secret.connecture_cms_key.arn
}

############################
## CoreAPI Job Runner     ##
## Queue Outputs          ##
############################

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
