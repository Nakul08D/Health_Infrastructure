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

variable "aws_profile" {
  description = "AWS CLI profile to use"
  type        = string
  default     = "default"
}

variable "vpc_id" {
  description = "VPC ID for Keycloak resources"
  type        = string
  default     = "vpc-09cd8663c2b84b41f"
}

variable "availability_zones" {
  description = "List of availability zones for RDS and ECS deployment"
  type        = list(string)
  default     = ["us-west-1a", "us-west-1b"]
}

variable "alb_subnet_ids" {
  description = "List of subnet IDs for the Application Load Balancer (public subnets required for internet-facing ALB)"
  type        = list(string)
  default = [
    "subnet-0d4f0431f35096e15", # us-west-1a public subnet (192.168.1.0/24)
    "subnet-083dea3ee5ba5d539"  # us-west-1b public subnet (192.168.2.0/24)
  ]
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
  default     = "db.t3.micro"
}

variable "db_allocated_storage" {
  description = "Allocated storage for RDS in GB"
  type        = number
  default     = 20
}

variable "db_iops" {
  description = "IOPS for gp3 storage. Set to null to use default baseline. Custom IOPS requires >= 400 GB storage. Note: db.t3.micro may not deliver full IOPS performance."
  type        = number
  default     = null

  validation {
    condition     = var.db_iops == null || (var.db_iops >= 3000 && var.db_iops <= 16000)
    error_message = "IOPS must be null or between 3000 and 16000 for gp3 storage."
  }
}

variable "db_multi_az" {
  description = "Enable Multi-AZ deployment for RDS"
  type        = bool
  default     = false
}

variable "db_backup_retention_days" {
  description = "Number of days to retain backups"
  type        = number
  default     = 7
}

# ECS Configuration
variable "keycloak_image" {
  description = "Keycloak Docker image URI"
  type        = string
  default     = "quay.io/keycloak/keycloak:24.0.1"
}

variable "keycloak_hostname" {
  description = "Keycloak hostname (should be ALB DNS or custom domain)"
  type        = string
  default     = "keymaster-qa.qualexahealthcare.com"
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
  default     = 512
}

variable "ecs_memory" {
  description = "Memory in MB for ECS task"
  type        = number
  default     = 1024
}

variable "ecs_desired_count" {
  description = "Desired number of ECS tasks"
  type        = number
  default     = 2
}

variable "ecs_assign_public_ip" {
  description = "Assign public IPs to ECS tasks (set true when running in public subnets without NAT)"
  type        = bool
  default     = true
}

variable "ecs_max_capacity" {
  description = "Maximum number of ECS tasks for auto-scaling"
  type        = number
  default     = 4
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
