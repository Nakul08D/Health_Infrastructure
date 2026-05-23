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

variable "aws_profile" {
  description = "AWS CLI profile to use"
  type        = string
  default     = "default"
}

variable "vpc_id" {
  description = "VPC ID for Keycloak resources"
  type        = string
}

variable "availability_zones" {
  description = "List of availability zones for RDS and ECS deployment"
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b"]
}

variable "acm_certificate_arn" {
  description = "ARN of the ACM certificate for HTTPS. If not provided, only HTTP will be available (not recommended for production)"
  type        = string
  default     = ""
}

# RDS Configuration
variable "db_name" {
  description = "Database name for Keycloak"
  type        = string
  default     = "keycloak"
}

variable "db_username" {
  description = "Master username for RDS database"
  type        = string
  default     = "keycloak_admin"
}

variable "db_password" {
  description = "Master password for RDS database"
  type        = string
  sensitive   = true

  validation {
    condition = (
      length(var.db_password) >= 12 &&
      can(regex("[A-Z]", var.db_password)) &&
      can(regex("[a-z]", var.db_password)) &&
      can(regex("[0-9]", var.db_password)) &&
      can(regex("[^A-Za-z0-9]", var.db_password))
    )
    error_message = "Password must be at least 12 characters long and contain at least one uppercase letter, one lowercase letter, one digit, and one special character."
  }
}

variable "db_engine_version" {
  description = "PostgreSQL engine version"
  type        = string
  default     = "16.1"
}

variable "db_instance_class" {
  description = "RDS instance type"
  type        = string
  default     = "db.t3.small"
}

variable "db_allocated_storage" {
  description = "Allocated storage for RDS in GB"
  type        = number
  default     = 100
}

variable "db_iops" {
  description = "IOPS for gp3 storage"
  type        = number
  default     = 3000
}

variable "db_multi_az" {
  description = "Enable Multi-AZ deployment for RDS"
  type        = bool
  default     = true
}

variable "db_backup_retention_days" {
  description = "Number of days to retain backups"
  type        = number
  default     = 30
}

# ECS Configuration
variable "keycloak_image" {
  description = "Keycloak Docker image URI (do not use the 'latest' tag in production; specify a version, e.g., quay.io/keycloak/keycloak:24.0.1)"
  type        = string
  default     = "quay.io/keycloak/keycloak:24.0.1"
}

variable "keycloak_hostname" {
  description = "Keycloak hostname (should be ALB DNS or custom domain)"
  type        = string
}

variable "keycloak_admin_user" {
  description = "Keycloak admin username"
  type        = string
  default     = "admin"
}

variable "keycloak_admin_password" {
  description = "Keycloak admin password"
  type        = string
  sensitive   = true

  validation {
    # Break down the password requirements for readability
    condition = (
      length(var.keycloak_admin_password) >= 12 &&
      can(regex("[A-Z]", var.keycloak_admin_password)) &&
      can(regex("[a-z]", var.keycloak_admin_password)) &&
      can(regex("[0-9]", var.keycloak_admin_password)) &&
      can(regex("[^A-Za-z0-9]", var.keycloak_admin_password))
    )
    error_message = "Password must be at least 12 characters long and contain at least one uppercase letter, one lowercase letter, one digit, and one special character."
  }
}

variable "ecs_cpu" {
  description = "CPU units for ECS task (256, 512, 1024, 2048, 4096)"
  type        = number
  default     = 1024
}

variable "ecs_memory" {
  description = "Memory in MB for ECS task"
  type        = number
  default     = 2048
}

variable "ecs_desired_count" {
  description = "Desired number of ECS tasks"
  type        = number
  default     = 3
}

variable "ecs_max_capacity" {
  description = "Maximum number of ECS tasks for auto-scaling"
  type        = number
  default     = 6
}

# Auto Scaling Configuration
variable "autoscaling_cpu_threshold" {
  description = "CPU utilization threshold for auto-scaling"
  type        = number
  default     = 70.0
}

variable "autoscaling_memory_threshold" {
  description = "Memory utilization threshold for auto-scaling"
  type        = number
  default     = 80.0
}

# Logging Configuration
variable "log_retention_days" {
  description = "CloudWatch log retention in days"
  type        = number
  default     = 30
}
