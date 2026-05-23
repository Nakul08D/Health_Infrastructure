output "vpc_id" {
  description = "ID of the VPC"
  value       = data.aws_vpc.main.id
}

output "alb_dns_name" {
  description = "DNS name of the Application Load Balancer"
  value       = aws_lb.keycloak.dns_name
}

output "alb_arn" {
  description = "ARN of the Application Load Balancer"
  value       = aws_lb.keycloak.arn
}

output "alb_zone_id" {
  description = "Zone ID of the Application Load Balancer"
  value       = aws_lb.keycloak.zone_id
}

output "rds_endpoint" {
  description = "RDS database endpoint"
  value       = aws_db_instance.keycloak.endpoint
}

output "rds_address" {
  description = "RDS database address (without port)"
  value       = aws_db_instance.keycloak.address
}

output "rds_port" {
  description = "RDS database port"
  value       = aws_db_instance.keycloak.port
}

output "rds_identifier" {
  description = "RDS database identifier"
  value       = aws_db_instance.keycloak.identifier
}

output "ecs_cluster_name" {
  description = "Name of the ECS cluster"
  value       = aws_ecs_cluster.keycloak.name
}

output "ecs_service_name" {
  description = "Name of the ECS service"
  value       = aws_ecs_service.keycloak.name
}

output "cloudwatch_log_group" {
  description = "CloudWatch log group name for ECS logs"
  value       = aws_cloudwatch_log_group.ecs.name
}

output "alb_target_group_arn" {
  description = "ARN of the ALB target group"
  value       = aws_lb_target_group.keycloak.arn
}

output "keycloak_url" {
  description = "URL to access Keycloak (uses HTTPS if certificate is configured)"
  value       = var.acm_certificate_arn != "" ? "https://${aws_lb.keycloak.dns_name}" : "http://${aws_lb.keycloak.dns_name}"
}

output "db_password_secret_arn" {
  description = "ARN of the database password secret in Secrets Manager"
  value       = aws_secretsmanager_secret.db_password.arn
}

output "admin_password_secret_arn" {
  description = "ARN of the admin password secret in Secrets Manager"
  value       = aws_secretsmanager_secret.admin_password.arn
}
