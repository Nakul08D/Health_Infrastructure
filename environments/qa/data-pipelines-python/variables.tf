#############################
# General
#############################
variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-west-1"
}

variable "environment" {
  description = "Environment name (dev, qa, or prod)"
  type        = string
  default     = "qa"
}

#############################
# Naming
#############################
variable "ecs_cluster_name" {
  description = "Name of the ECS cluster"
  type        = string
  default     = "data-pipelines-python-qa"
}

variable "ecs_service_name" {
  description = "Name of the ECS service"
  type        = string
  default     = "data-pipelines-python-qa-service"
}

variable "ecs_task_family" {
  description = "Task definition family name"
  type        = string
  default     = "data-pipelines-python-qa"
}

variable "container_name" {
  description = "Container name inside task definition"
  type        = string
  default     = "data-pipelines-python-qa"
}

#############################
# Compute / Task
#############################
variable "ecs_task_cpu" {
  description = "CPU units for the task"
  type        = string
  default     = "512"
}

variable "ecs_task_memory" {
  description = "Memory for the task (MB)"
  type        = string
  default     = "1024"
}

variable "container_port" {
  description = "Exposed container port"
  type        = number
  default     = 8000
}

variable "ecs_desired_count" {
  description = "Desired number of tasks"
  type        = number
  default     = 1
}

variable "docker_image_tag" {
  description = "Docker image tag to deploy"
  type        = string
  default     = "latest"
}

#############################
# ECR
#############################
variable "ecr_repository_name" {
  description = "ECR repository name"
  type        = string
  default     = "data-pipelines-python-qa"
}

variable "ecr_image_tag_mutability" {
  description = "Tag mutability setting"
  type        = string
  default     = "MUTABLE"
}

variable "ecr_scan_on_push" {
  description = "Enable image scanning"
  type        = bool
  default     = true
}

#############################
# IAM Roles
#############################
variable "task_execution_role_name" {
  description = "Name of ECS task execution role"
  type        = string
  default     = "ecsTaskExecutionRole"
}

variable "task_role_name" {
  description = "Name of ECS task role"
  type        = string
  default     = "data-pipelines-task-role-qa"
}

#############################
# Networking
#############################
variable "vpc_id" {
  description = "VPC ID"
  type        = string
  default     = "vpc-09cd8663c2b84b41f"
}

variable "subnet_ids" {
  description = "Subnet IDs for ECS service"
  type        = list(string)
  default = [
    "subnet-0178715868c6eb836",
    "subnet-02f989d1852fb8d6e"
  ]
}

variable "alb_subnet_ids" {
  description = "Subnets for ALB"
  type        = list(string)
  default = [
    "subnet-0178715868c6eb836",
    "subnet-02f989d1852fb8d6e"
  ]
}

variable "ecs_security_group_name" {
  description = "Name of the ECS tasks security group"
  type        = string
  default     = "data-pipelines-python-qa-ecs-sg"
}

variable "security_group_ids" {
  description = "Additional security groups for service ENIs (if any)"
  type        = list(string)
  default     = []
}

#############################
# Load Balancer
#############################
variable "alb_name" {
  description = "ALB name"
  type        = string
  default     = "data-pipelines-python-qa-alb"
}

variable "alb_security_group_name" {
  description = "ALB security group name"
  type        = string
  default     = "data-pipelines-python-qa-alb-sg"
}

variable "target_group_name" {
  description = "Target group name"
  type        = string
  default     = "data-pipelines-python-qa-tg"
}

variable "ssl_certificate_arn" {
  description = "ARN of the SSL certificate for HTTPS listener"
  type        = string
  default     = ""
}

variable "enable_https" {
  description = "Enable creation of HTTPS listener on the ALB"
  type        = bool
  default     = false
}

variable "health_check_path" {
  description = "Path used for container health check"
  type        = string
  default     = "/health"
}

variable "health_check_grace_period_seconds" {
  description = "Grace period before service health checks"
  type        = number
  default     = 120
}

#############################
# Logs
#############################
variable "log_retention_days" {
  description = "CloudWatch log retention"
  type        = number
  default     = 7
}

#############################
# OpenTelemetry
#############################
variable "enable_otel" {
  description = "Enable OpenTelemetry sidecar"
  type        = bool
  default     = true
}

variable "otel_service_name" {
  description = "OpenTelemetry service name"
  type        = string
  default     = "data-pipelines-python"
}

variable "otel_exporter_otlp_endpoint" {
  description = "OpenTelemetry OTLP exporter endpoint"
  type        = string
  default     = "http://adot-collector:4317"
}

variable "otel_exporter_otlp_protocol" {
  description = "OpenTelemetry OTLP protocol (grpc or http/proto)"
  type        = string
  default     = "grpc"
}

variable "otel_collector_container_name" {
  description = "ADOT Collector container name"
  type        = string
  default     = "adot-collector"
}

variable "otel_collector_image" {
  description = "ADOT Collector Docker image"
  type        = string
  default     = "public.ecr.aws/aws-observability/aws-otel-collector:latest"
}

variable "otel_metrics_namespace" {
  description = "CloudWatch metrics namespace for OTEL metrics"
  type        = string
  default     = "data-pipelines-python-otel"
}

#############################
# Extra Environment Vars (optional)
#############################
variable "extra_environment" {
  description = "Additional environment variables for container (list of objects: name/value)"
  type = list(object({
    name  = string
    value = string
  }))
  default = []
}

#############################
# Secrets Manager integration
#############################
variable "secrets_manager_secret_name" {
  description = "AWS Secrets Manager secret name containing app configuration keys"
  type        = string
  default     = "data-pipelines-python-qa"
}

variable "secret_values" {
  description = "Secret values to store in Secrets Manager"
  type        = map(string)
  default     = {}
  sensitive   = true
}

variable "secret_keys" {
  description = "List of secret keys to inject into the container"
  type        = list(string)
  default = [
    "API_ENV",
    "API_HOST",
    "API_PORT",
    "AWS_REGION",
    "CONNECTURE_BASE_PREFIX",
    "CONNECTURE_DELETE_REMOTE_AFTER_SUCCESS",
    "CONNECTURE_REMOTE_PATH",
    "CONNECTURE_SECRET_NAME",
    "CONNECTURE_SFTP_HOST",
    "CONNECTURE_SFTP_PORT",
    "CONNECTURE_SFTP_USER",
    "COREAPI_BASE_URL",
    "LOG_LEVEL",
    "MEDWATCH_BASE_PREFIX",
    "MEDWATCH_DELETE_REMOTE_AFTER_SUCCESS",
    "MEDWATCH_REMOTE_PATH",
    "MEDWATCH_SECRET_NAME",
    "MEDWATCH_SFTP_HOST",
    "MEDWATCH_SFTP_PORT",
    "MEDWATCH_SFTP_USER",
    "OTEL_SECRET_NAME",
    "REVELEERLISHIST_BASE_PREFIX",
    "REVELEERLISHIST_DELETE_REMOTE_AFTER_SUCCESS",
    "REVELEERLISHIST_REMOTE_PATH",
    "REVELEERLISHIST_SECRET_NAME",
    "REVELEERLISHIST_SFTP_HOST",
    "REVELEERLISHIST_SFTP_PORT",
    "REVELEERLISHIST_SFTP_USER",
    "REVELEERMMR_BASE_PREFIX",
    "REVELEERMMR_DELETE_REMOTE_AFTER_SUCCESS",
    "REVELEERMMR_REMOTE_PATH",
    "REVELEERMMR_SECRET_NAME",
    "REVELEERMMR_SFTP_HOST",
    "REVELEERMMR_SFTP_PORT",
    "REVELEERMMR_SFTP_USER",
    "S3_BUCKET",
    "SERVICE_NAME",
    "VBA_BASE_PREFIX",
    "VBA_REMOTE_PATH",
    "VBA_SECRET_NAME",
    "VBA_SFTP_HOST",
    "VBA_SFTP_PORT",
    "VBA_SFTP_USER",
    "VENDORS",
    "SQS_QUEUE_URL",
    "ENABLE_SQS_LISTENER"
  ]
}
