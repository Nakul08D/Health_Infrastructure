variable "aws_region" {
  description = "AWS region for resources"
  type        = string
}

variable "environment" {
  description = "Environment name (dev or prod)"
  type        = string
}

variable "aws_account_id" {
  description = "AWS Account ID"
  type        = string
}

# ECR Configuration
variable "ecr_repository_name" {
  description = "Name of the ECR repository"
  type        = string
}

variable "ecr_image_tag_mutability" {
  description = "Tag mutability setting for the ECR repository"
  type        = string
  default     = "MUTABLE"
}

variable "ecr_scan_on_push" {
  description = "Enable image scanning on push"
  type        = bool
  default     = true
}

# ECS Configuration
variable "ecs_cluster_name" {
  description = "Name of the ECS cluster"
  type        = string
}

variable "ecs_service_name" {
  description = "Name of the ECS service"
  type        = string
}

variable "ecs_task_family" {
  description = "Family name for the ECS task definition"
  type        = string
}

variable "ecs_task_cpu" {
  description = "CPU units for the ECS task"
  type        = string
  default     = "256"
}

variable "ecs_task_memory" {
  description = "Memory for the ECS task"
  type        = string
  default     = "512"
}

variable "ecs_desired_count" {
  description = "Desired number of tasks"
  type        = number
  default     = 1
}

variable "container_port" {
  description = "Port exposed by the container"
  type        = number
  default     = 8000
}

# Docker Image
variable "docker_image_tag" {
  description = "Docker image tag to deploy"
  type        = string
  default     = "latest"
}

# Secrets Manager
# Task Execution Role
variable "task_execution_role_name" {
  description = "Name for the ECS task execution role"
  type        = string
  default     = "ecsTaskExecutionRole"
}

# Task Role
variable "task_role_name" {
  description = "Name for the ECS task role"
  type        = string
  default     = "ecsTaskRole"
}

# VPC and Networking
variable "vpc_id" {
  description = "VPC ID for ECS deployment"
  type        = string
  default     = "vpc-00c06bd76378f5310"
}

variable "subnet_ids" {
  description = "Subnet IDs for ECS service"
  type        = list(string)
  default     = []
}

variable "security_group_ids" {
  description = "Security group IDs for ECS service"
  type        = list(string)
  default     = []
}

variable "alb_subnet_ids" {
  description = "List of subnet IDs for the load balancer"
  type        = list(string)
  default = [
    "subnet-08a5ce70db6a55be0",
    "subnet-0990c97df0b8b176c",
    "subnet-0ff07c954589048e5"
  ]
}

# Load Balancer Configuration
variable "alb_name" {
  description = "Name of the Application Load Balancer"
  type        = string
  default     = "Updated-coreapi-dev"
}

variable "alb_security_group_name" {
  description = "Name of the ALB security group"
  type        = string
  default     = "Alb-SG"
}

variable "target_group_name" {
  description = "Name of the target group"
  type        = string
  default     = "updated-coreapi-TG"
}

variable "ssl_certificate_arn" {
  description = "ARN of the SSL certificate for HTTPS listener"
  type        = string
  default     = "arn:aws:acm:us-east-2:529088256236:certificate/3a5d00b0-6f0e-4a69-af20-5ff5b5ca9f1e"
}

variable "health_check_grace_period_seconds" {
  description = "Health check grace period in seconds for ECS service"
  type        = number
  default     = 150
}

variable "container_name" {
  description = "Name of the container in the task definition"
  type        = string
  default     = "updatedcoreapi"
}

# CloudWatch Logs
variable "log_retention_days" {
  description = "CloudWatch logs retention in days"
  type        = number
  default     = 7
}

# Health Check Configuration
variable "health_check_path" {
  description = "Path for container health check endpoint"
  type        = string
  default     = "/health"
}

variable "health_check_interval" {
  description = "Health check interval in seconds"
  type        = number
  default     = 30
}

variable "health_check_timeout" {
  description = "Health check timeout in seconds"
  type        = number
  default     = 5
}

variable "health_check_retries" {
  description = "Number of health check retries"
  type        = number
  default     = 3
}

variable "health_check_start_period" {
  description = "Health check start period in seconds"
  type        = number
  default     = 60
}

# CoreAPI-specific variables
variable "api_host" {
  description = "API host for CoreAPI"
  type        = string
  default     = "0.0.0.0"
}

variable "api_port" {
  description = "API port for CoreAPI"
  type        = number
  default     = 8000
}

variable "container_env" {
  description = "Container environment (Development, Production, etc.)"
  type        = string
  default     = "Development"
}

variable "debug" {
  description = "Debug mode for CoreAPI"
  type        = string
  default     = "false"
}

variable "cms_base_url" {
  description = "CMS base URL"
  type        = string
}

variable "cms_secret_name" {
  description = "CMS secret name"
  type        = string
}

variable "cors_allowed_origins" {
  description = "CORS allowed origins for CoreAPI"
  type        = list(string)
}

variable "database_secret_name" {
  description = "AWS Secrets Manager secret name containing the database URL for CoreAPI"
  type        = string
  default     = "coreapi-dev-db"
}

variable "etl_batch_size" {
  description = "ETL batch size for CoreAPI"
  type        = number
  default     = 5000
}

variable "etl_data_path" {
  description = "ETL data path for CoreAPI"
  type        = string
  default     = "./data"
}

variable "etl_log_level" {
  description = "ETL log level for CoreAPI"
  type        = string
  default     = "DEBUG"
}

variable "keycloak_client_id" {
  description = "Keycloak client ID"
  type        = string
}

variable "keycloak_secret_name" {
  description = "AWS Secrets Manager secret name containing the Keycloak client secret"
  type        = string
}

variable "keycloak_realm" {
  description = "Keycloak realm"
  type        = string
}

variable "keycloak_url" {
  description = "Keycloak URL"
  type        = string
}

variable "log_level" {
  description = "Log level for CoreAPI"
  type        = string
  default     = "DEBUG"
}

variable "sqs_job_queue_url" {
  description = "SQS job queue URL for CoreAPI"
  type        = string
  default     = ""
}
