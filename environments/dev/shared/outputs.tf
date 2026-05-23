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

output "smtp_config_secret_arn" {
  description = "ARN of the SMTP configuration secret for Office 365"
  value       = aws_secretsmanager_secret.smtp_config.arn
}

output "sftp_config_secret_arn" {
  description = "ARN of the SFTP configuration secret for Nations Benefits"
  value       = aws_secretsmanager_secret.sftp_config.arn
}

output "qhs_xfer_bucket_name" {
  description = "Name of the qhs-xfer S3 bucket"
  value       = aws_s3_bucket.qhs_xfer.id
}

output "grafana_workspace_id" {
  description = "ID of the AWS Managed Grafana workspace"
  value       = var.enable_grafana ? aws_grafana_workspace.shared[0].id : null
}

output "grafana_workspace_arn" {
  description = "ARN of the AWS Managed Grafana workspace"
  value       = var.enable_grafana ? aws_grafana_workspace.shared[0].arn : null
}

output "grafana_workspace_endpoint" {
  description = "Endpoint URL of the AWS Managed Grafana workspace"
  value       = var.enable_grafana ? aws_grafana_workspace.shared[0].endpoint : null
}
