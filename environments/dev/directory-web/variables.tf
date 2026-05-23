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

variable "cluster_name" {
  description = "Name of the ECS cluster"
  type        = string
  default     = "directory-web-dev"
}

variable "service_name" {
  description = "Name of the ECS service"
  type        = string
  default     = "directory-web-service"
}

variable "task_family" {
  description = "Family name for the ECS task definition"
  type        = string
  default     = "directory-web-dev"
}

variable "container_name" {
  description = "Name of the container"
  type        = string
  default     = "directory-web"
}

variable "container_port" {
  description = "Port exposed by the container"
  type        = number
  default     = 80
}

variable "task_cpu" {
  description = "CPU units for the task"
  type        = string
  default     = "512"
}

variable "task_memory" {
  description = "Memory for the task in MB"
  type        = string
  default     = "1024"
}

variable "container_memory" {
  description = "Memory for the container in MB"
  type        = number
  default     = 1024
}

variable "desired_count" {
  description = "Desired number of tasks"
  type        = number
  default     = 1
}

variable "ecr_repository_name" {
  description = "Name of the ECR repository"
  type        = string
  default     = "directory-web-dev"
}

variable "ecr_image_tag" {
  description = "Tag of the ECR image to deploy"
  type        = string
  default     = "latest"
}

variable "vpc_id" {
  description = "ID of the VPC"
  type        = string
  default     = "vpc-00c06bd76378f5310"
}

variable "subnet_ids" {
  description = "List of subnet IDs for the load balancer"
  type        = list(string)
  default = [
    "subnet-08a5ce70db6a55be0",
    "subnet-0990c97df0b8b176c",
    "subnet-0ff07c954589048e5"
  ]
}

variable "alb_name" {
  description = "Name of the Application Load Balancer"
  type        = string
  default     = "Directory-web-dev"
}

variable "alb_security_group_name" {
  description = "Name of the ALB security group"
  type        = string
  default     = "directory-web-alb"
}

variable "target_group_name" {
  description = "Name of the target group"
  type        = string
  default     = "directory-web-tg"
}

variable "task_role_arn" {
  description = "ARN of the IAM role for the ECS task"
  type        = string
  default     = "arn:aws:iam::529088256236:role/ecsTaskExecutionRole"
}

variable "execution_role_arn" {
  description = "ARN of the IAM role for ECS task execution"
  type        = string
  default     = "arn:aws:iam::529088256236:role/ecsTaskExecutionRole"
}

variable "ssl_certificate_arn" {
  description = "ARN of the SSL certificate for HTTPS listener"
  type        = string
  default     = "arn:aws:acm:us-east-2:529088256236:certificate/3a5d00b0-6f0e-4a69-af20-5ff5b5ca9f1e"
}

variable "health_check_grace_period" {
  description = "Health check grace period in seconds"
  type        = number
  default     = 120
}

# Environment variables for the container
variable "vite_encryption_key" {
  description = "Encryption key for Vite"
  type        = string
  default     = "local-key"
}

variable "vite_keycloak_realm" {
  description = "Keycloak realm"
  type        = string
  default     = "master"
}

variable "vite_coreapi_base_url" {
  description = "Base URL for Core API"
  type        = string
  default     = "https://dev-api.healthy-ms.com"
}

variable "vite_keycloak_url" {
  description = "Keycloak URL"
  type        = string
  default     = "https://keymaster-dev.qualexahealthcare.com"
}

variable "vite_keycloak_client_id" {
  description = "Keycloak client ID"
  type        = string
  default     = "React frontend"
}

variable "vite_keycloak_redirect_uri" {
  description = "Keycloak redirect URI"
  type        = string
  default     = "https://dev-directory.healthy-ms.com/"
}
