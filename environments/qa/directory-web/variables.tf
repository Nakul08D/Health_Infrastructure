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

variable "cluster_name" {
  description = "Name of the ECS cluster"
  type        = string
  default     = "directory-web-qa"
}

variable "service_name" {
  description = "Name of the ECS service"
  type        = string
  default     = "directory-web-qa-service"
}

variable "task_family" {
  description = "Family name for the ECS task definition"
  type        = string
  default     = "directory-web-qa"
}

variable "container_name" {
  description = "Name of the container"
  type        = string
  default     = "directory-web-qa"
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
  default     = "directory-web-qa"
}

variable "ecr_image_tag" {
  description = "Tag of the ECR image to deploy"
  type        = string
  default     = "latest"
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

variable "task_execution_role_name" {
  description = "Name of the ECS task execution role"
  type        = string
  default     = "ecsTaskExecutionRole"
}

variable "vpc_id" {
  description = "ID of the VPC"
  type        = string
  default     = "vpc-09cd8663c2b84b41f"
}

variable "subnet_ids" {
  description = "List of subnet IDs for ECS service (private subnets)"
  type        = list(string)
  default = [
    "subnet-0178715868c6eb836",
    "subnet-02f989d1852fb8d6e"
  ]
}

variable "alb_subnet_ids" {
  description = "List of subnet IDs for the Application Load Balancer (public subnets required for internet-facing ALB)"
  type        = list(string)
  default = [
    "subnet-0d4f0431f35096e15", # us-west-1a public subnet (192.168.1.0/24)
    "subnet-083dea3ee5ba5d539"  # us-west-1b public subnet (192.168.2.0/24)
  ]
}

variable "ecs_security_group_name" {
  description = "Name of the ECS tasks security group"
  type        = string
  default     = "directory-web-qa-ecs-sg"
}

variable "alb_name" {
  description = "Name of the Application Load Balancer"
  type        = string
  default     = "directory-web-qa"
}

variable "alb_security_group_name" {
  description = "Name of the ALB security group"
  type        = string
  default     = "directory-web-qa-alb-sg"
}

variable "target_group_name" {
  description = "Name of the target group"
  type        = string
  default     = "directory-web-qa-tg"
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
  description = "Path for health check"
  type        = string
  default     = "/"
}

variable "health_check_grace_period" {
  description = "Health check grace period in seconds"
  type        = number
  default     = 120
}

variable "log_retention_days" {
  description = "CloudWatch log retention in days"
  type        = number
  default     = 7
}

# Environment variables for the container
variable "vite_encryption_key" {
  description = "Encryption key for Vite"
  type        = string
  default     = "qa-key"
}

variable "vite_api_url" {
  description = "API URL for Vite"
  type        = string
  default     = "https://qa-api.healthy-ms.com"
}

variable "vite_coreapi_base_url" {
  description = "Base URL for Core API"
  type        = string
  default     = "https://qa-api.healthy-ms.com"
}

variable "vite_cms_provider_directory_url" {
  description = "CMS Provider Directory URL for Vite"
  type        = string
  default     = "https://qhs-xfer.s3.amazonaws.com/cms-provider-directory"
}

variable "vite_keycloak_realm" {
  description = "Keycloak realm"
  type        = string
  default     = "master"
}

variable "vite_keycloak_url" {
  description = "Keycloak URL"
  type        = string
  default     = "https://keymaster-qa.qualexahealthcare.com"
}

variable "vite_keycloak_client_id" {
  description = "Keycloak client ID"
  type        = string
  default     = "React frontend"
}

variable "vite_keycloak_redirect_uri" {
  description = "Keycloak redirect URI"
  type        = string
  default     = "https://qa-directory.healthy-ms.com/"
}

variable "app_name" {
  description = "Application name for tagging and naming resources"
  type        = string
  default     = "directory-web"
}

variable "container_image" {
  description = "Container image to deploy (can be ECR or public image)"
  type        = string
  default     = "nginx:latest"
}

variable "vite_keycloak_client" {
  description = "Keycloak client name"
  type        = string
  default     = "directory-web"
}

variable "vite_api_base_url" {
  description = "Base URL for API"
  type        = string
  default     = "https://qa-api.healthy-ms.com"
}

variable "vite_environment" {
  description = "Environment identifier for the application"
  type        = string
  default     = "qa"
}

variable "certificate_arn" {
  description = "ARN of the SSL certificate for HTTPS (alias for ssl_certificate_arn)"
  type        = string
  default     = ""
}
