#############################
# General
#############################
variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-2"
}

variable "environment" {
  description = "Environment name (dev or prod)"
  type        = string
  default     = "dev"
}

#############################
# Naming
#############################
variable "ecs_cluster_name" {
  description = "Name of the ECS cluster (existing)"
  type        = string
  default     = "data-pipelines-python-dev"
}

variable "ecs_service_name" {
  description = "Name of the ECS service (existing)"
  type        = string
  default     = "data-pipelines-python-service"
}

variable "ecs_task_family" {
  description = "Task definition family name"
  type        = string
  default     = "data-pipelines-python-dev"
}

variable "container_name" {
  description = "Container name inside task definition"
  type        = string
  default     = "data-pipelines-python"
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
  default     = 2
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
  description = "Existing ECR repository name"
  type        = string
  default     = "data-pipelines-python-dev"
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
# IAM Roles (existing names to import)
#############################
variable "task_execution_role_name" {
  description = "Name of existing ECS task execution role"
  type        = string
  default     = "ecsTaskExecutionRole"
}

variable "task_role_name" {
  description = "Name of existing ECS task role"
  type        = string
  default     = "data-pipelines-task-role" # update if different
}

#############################
# Networking
#############################
variable "vpc_id" {
  description = "VPC ID"
  type        = string
  default     = "vpc-00c06bd76378f5310"
}

variable "alb_subnet_ids" {
  description = "Subnets for ALB"
  type        = list(string)
  default = [
    "subnet-08a5ce70db6a55be0",
    "subnet-0990c97df0b8b176c",
    "subnet-0ff07c954589048e5"
  ]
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
  default     = "data-pipelines-python-alb"
}

variable "alb_security_group_name" {
  description = "ALB security group name"
  type        = string
  default     = "data-pipelines-python-alb-sg"
}

variable "alb_security_group_id" {
  description = "Existing ALB security group ID (use to avoid recreation)"
  type        = string
  default     = "sg-03f2d87f9d95aff58"
}

variable "target_group_name" {
  description = "Target group name"
  type        = string
  default     = "data-pipelines-python-tg"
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
  default     = "data-pipelines-python-dev"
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
