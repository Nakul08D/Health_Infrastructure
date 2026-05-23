variable "aws_region" {
  description = "AWS region to use"
  type        = string
  default     = "us-west-1"
}

variable "environment" {
  description = "Deployment environment name (e.g., dev, staging, prod)"
  type        = string
  default     = "qa"
}

variable "key_name" {
  description = "EC2 key pair name in us-west-1"
  type        = string
}
