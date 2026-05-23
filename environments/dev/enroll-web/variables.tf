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
  default     = false
}

# ECS Configuration
variable "ecs_cluster_name" {
  description = "Name of the ECS cluster"
  type        = string
}

variable "ecs_service_name" {
  description = "Name of the ECS service for frontend"
  type        = string
}

variable "ecs_service_name_api" {
  description = "Name of the ECS service for API"
  type        = string
}

variable "ecs_task_family" {
  description = "Family name for the ECS task definition"
  type        = string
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

variable "ecs_desired_count_frontend" {
  description = "Desired number of tasks for frontend"
  type        = number
  default     = 1
}

variable "ecs_desired_count_api" {
  description = "Desired number of tasks for API"
  type        = number
  default     = 1
}

variable "container_port_frontend" {
  description = "Port exposed by the frontend container"
  type        = number
  default     = 3000
}

variable "container_port_api" {
  description = "Port exposed by the API container"
  type        = number
  default     = 3001
}

variable "container_memory" {
  description = "Memory for the container"
  type        = number
  default     = 1024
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
  default     = "enroll-web-dev"
}

variable "alb_security_group_name" {
  description = "Name of the ALB security group"
  type        = string
  default     = "enroll-web-alb"
}

variable "target_group_name_frontend" {
  description = "Name of the target group for frontend"
  type        = string
  default     = "enroll-web-tg"
}

variable "target_group_name_api" {
  description = "Name of the target group for API"
  type        = string
  default     = "enroll-web-dev-api"
}

variable "ssl_certificate_arn" {
  description = "ARN of the SSL certificate for HTTPS listener"
  type        = string
  default     = "arn:aws:acm:us-east-2:529088256236:certificate/3a5d00b0-6f0e-4a69-af20-5ff5b5ca9f1e"
}

variable "health_check_grace_period_seconds" {
  description = "Health check grace period in seconds for ECS service"
  type        = number
  default     = 120
}

variable "container_name" {
  description = "Name of the container in the task definition"
  type        = string
  default     = "enroll-web"
}

# CloudWatch Logs
variable "log_retention_days" {
  description = "CloudWatch logs retention in days"
  type        = number
  default     = 7
}

# Health Check Configuration
variable "health_check_path_frontend" {
  description = "Path for frontend health check endpoint"
  type        = string
  default     = "/"
}

variable "health_check_path_api" {
  description = "Path for API health check endpoint"
  type        = string
  default     = "/api/config"
}

# Application-specific environment variables
variable "node_env" {
  description = "Node environment"
  type        = string
  default     = "development"
}

variable "vite_api_url" {
  description = "Vite API URL for frontend"
  type        = string
  default     = "https://dev-enroll.healthy-ms.com"
}

variable "coreapi_base_url" {
  description = "Core API base URL"
  type        = string
  default     = "https://dev-api.healthy-ms.com"
}
