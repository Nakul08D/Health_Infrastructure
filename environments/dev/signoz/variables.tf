variable "aws_region" {
  description = "AWS region to use"
  type        = string
  default     = "us-east-2"
}

variable "environment" {
  description = "Deployment environment name (e.g., dev, staging, prod)"
  type        = string
  default     = "dev"
}
