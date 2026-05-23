variable "aws_region" {
  description = "AWS region for deployment"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "prod"
}

variable "vpc_id" {
  description = "VPC ID for the deployment"
  type        = string
}

variable "subnet_ids" {
  description = "List of subnet IDs for ECS tasks (private subnets)"
  type        = list(string)
}

variable "alb_subnet_ids" {
  description = "List of subnet IDs for the ALB (public subnets)"
  type        = list(string)
}

variable "ecs_cluster_name" {
  description = "Name of the ECS cluster"
  type        = string
  default     = "coreapi-alembic-prod"
}

variable "ecs_service_name" {
  description = "Name of the ECS service"
  type        = string
  default     = "coreapi-alembic-prod"
}

variable "ecs_task_family" {
  description = "ECS task definition family name"
  type        = string
  default     = "coreapiupdatedprod"
}

variable "container_name" {
  description = "Name of the container"
  type        = string
  default     = "updatedcoreapiprod"
}

variable "container_port" {
  description = "Port exposed by the container"
  type        = number
  default     = 8000
}

variable "ecs_task_cpu" {
  description = "CPU units for the ECS task (512 = 0.5 vCPU)"
  type        = string
  default     = "512"
}

variable "ecs_task_memory" {
  description = "Memory for the ECS task in MB"
  type        = string
  default     = "2048"
}

variable "ecs_desired_count" {
  description = "Desired number of ECS tasks"
  type        = number
  default     = 1
}

variable "ecr_repository_name" {
  description = "Name of the ECR repository"
  type        = string
  default     = "coreapi-updated-prod"
}

variable "ecr_image_tag" {
  description = "ECR image tag to deploy"
  type        = string
  default     = "latest"
}

variable "alb_name" {
  description = "Name of the Application Load Balancer"
  type        = string
  default     = "coreapi-alembic-prod"
}

variable "target_group_name" {
  description = "Name of the target group"
  type        = string
  default     = "coreapi-updated-alembic-prod"
}

variable "health_check_path" {
  description = "Health check path for the target group"
  type        = string
  default     = "/docs"
}

variable "health_check_grace_period" {
  description = "Health check grace period in seconds"
  type        = number
  default     = 120
}

variable "certificate_arn" {
  description = "ARN of the SSL certificate for HTTPS listener"
  type        = string
}

variable "task_execution_role_name" {
  description = "Name of the ECS task execution IAM role"
  type        = string
  default     = "ecsTaskExecutionRole"
}

variable "task_role_name" {
  description = "Name of the ECS task IAM role"
  type        = string
  default     = "ecsTaskExecutionRole"
}

variable "db_instance_identifier" {
  description = "RDS database instance identifier"
  type        = string
  default     = "coreapidb-prod"
}

variable "db_name" {
  description = "Name of the database"
  type        = string
  default     = "coreapiprod"
}

variable "db_username" {
  description = "Database master username"
  type        = string
  sensitive   = true
}

variable "db_password" {
  description = "Database master password"
  type        = string
  sensitive   = true
}

variable "db_instance_class" {
  description = "RDS instance class"
  type        = string
  default     = "db.t3.medium"
}

variable "db_allocated_storage" {
  description = "Allocated storage for RDS in GB"
  type        = number
  default     = 20
}

variable "db_engine_version" {
  description = "PostgreSQL engine version"
  type        = string
  default     = "17.4"
}

variable "s3_bucket_name" {
  description = "S3 bucket name for application data"
  type        = string
  default     = "qhs-xfer-prod"
}

variable "sqs_queue_name" {
  description = "SQS queue name for job processing"
  type        = string
  default     = "QHSCOREAPIJOBRUNNER-PROD"
}

variable "log_group_name" {
  description = "CloudWatch log group name"
  type        = string
  default     = "/ecs/coreapiupdatedprod"
}

variable "log_retention_days" {
  description = "CloudWatch log retention in days"
  type        = number
  default     = 30
}
