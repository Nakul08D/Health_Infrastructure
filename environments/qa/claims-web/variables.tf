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

variable "aws_account_id" {
  description = "AWS Account ID"
  type        = string
}

# ECR Configuration
variable "ecr_repository_name" {
  description = "Name of the ECR repository"
  type        = string
  default     = "claims-web-qa"
}

variable "bff_ecr_repository_name" {
  description = "Name of the BFF ECR repository"
  type        = string
  default     = "claims-web-bff-qa"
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
  default     = "claims-web-qa"
}

variable "ecs_service_name" {
  description = "Name of the ECS service"
  type        = string
  default     = "claims-web-qa-service"
}

variable "ecs_task_family" {
  description = "Family name for the ECS task definition"
  type        = string
  default     = "claims-web-qa"
}

variable "ecs_task_cpu" {
  description = "CPU units for the ECS task"
  type        = string
  default     = "512"
}

variable "ecs_task_memory" {
  description = "Memory for the ECS task"
  type        = string
  default     = "1024"
}

variable "ecs_desired_count" {
  description = "Desired number of tasks"
  type        = number
  default     = 1
}

variable "frontend_container_name" {
  description = "Name of the frontend container"
  type        = string
  default     = "claims-web-qa"
}

variable "frontend_container_port" {
  description = "Port exposed by the frontend container"
  type        = number
  default     = 80
}

variable "frontend_docker_image_tag" {
  description = "Docker image tag for frontend container"
  type        = string
  default     = "latest"
}

variable "bff_container_name" {
  description = "Name of the BFF container"
  type        = string
  default     = "claims-web-bff-qa"
}

variable "bff_container_port" {
  description = "Port exposed by the BFF container"
  type        = number
  default     = 3000
}

variable "bff_docker_image_tag" {
  description = "Docker image tag for BFF container"
  type        = string
  default     = "latest"
}

# Task Execution Role
variable "task_execution_role_name" {
  description = "Name for the ECS task execution role"
  type        = string
  default     = "ecsTaskExecutionRole"
}

# VPC and Networking
variable "vpc_id" {
  description = "VPC ID for ECS deployment"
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

variable "ecs_security_group_name" {
  description = "Name of the ECS tasks security group"
  type        = string
  default     = "claims-web-qa-ecs-sg"
}

variable "alb_subnet_ids" {
  description = "List of subnet IDs for the load balancer"
  type        = list(string)
  default = [
    "subnet-0178715868c6eb836",
    "subnet-02f989d1852fb8d6e"
  ]
}

# Load Balancer Configuration
variable "alb_name" {
  description = "Name of the Application Load Balancer"
  type        = string
  default     = "claims-web-qa"
}

variable "alb_security_group_name" {
  description = "Name of the ALB security group"
  type        = string
  default     = "claims-web-qa-alb-sg"
}

variable "target_group_name" {
  description = "Name of the target group"
  type        = string
  default     = "claims-web-qa-tg"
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

variable "health_check_grace_period_seconds" {
  description = "Health check grace period in seconds for ECS service"
  type        = number
  default     = 150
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
  default     = "/"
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

# Claims Web Application-specific variables
variable "vite_app_env" {
  description = "Vite application environment"
  type        = string
  default     = "qa"
}

variable "vite_keycloak_url" {
  description = "Keycloak URL for authentication"
  type        = string
  default     = "https://keymaster-qa.qualexahealthcare.com"
}

variable "vite_keycloak_realm" {
  description = "Keycloak realm"
  type        = string
  default     = "master"
}

variable "vite_keycloak_client_id" {
  description = "Keycloak client ID"
  type        = string
  default     = "React frontend"
}

variable "vite_api_base_url" {
  description = "API base URL for backend services"
  type        = string
  default     = "https://qa-api.healthy-ms.com"
}

variable "vite_cms_provider_directory_url" {
  description = "Public URL for the CMS provider directory PDF"
  type        = string
  default     = "https://qhs-xfer-qa.s3.us-west-1.amazonaws.com/cms-provider-directory/CMS_Provider_Directory.pdf"
}
