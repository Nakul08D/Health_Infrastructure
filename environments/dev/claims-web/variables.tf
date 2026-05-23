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

variable "bff_ecr_repository_name" {
  description = "Name of the BFF ECR repository"
  type        = string
  default     = "claims-web-bff-dev"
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

variable "frontend_container_name" {
  description = "Name of the frontend container"
  type        = string
  default     = "claims-web-dev"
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
  default     = "claims-web-bff-dev"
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

variable "container_port" {
  description = "Port exposed by the container (legacy, use frontend_container_port)"
  type        = number
  default     = 80
}

variable "container_name" {
  description = "Name of the container in the task definition (legacy, use frontend_container_name)"
  type        = string
  default     = "claims-web-dev"
}

# Docker Image
variable "docker_image_tag" {
  description = "Docker image tag to deploy"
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
  default     = "claims-web-dev"
}

variable "alb_security_group_name" {
  description = "Name of the ALB security group"
  type        = string
  default     = "claims-web-alb-sg"
}

variable "target_group_name" {
  description = "Name of the target group"
  type        = string
  default     = "claims-web-tg"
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
  default     = "dev"
}

variable "vite_keycloak_url" {
  description = "Keycloak URL for authentication"
  type        = string
  default     = "https://keymaster-dev.qualexahealthcare.com"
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
  default     = "http://localhost:3001"
}

variable "vite_cms_provider_directory_url" {
  description = "Public URL for the CMS provider directory PDF"
  type        = string
  default     = "https://qhs-xfer.s3.us-east-2.amazonaws.com/cms-provider-directory/CMS_Provider_Directory.pdf"
}
