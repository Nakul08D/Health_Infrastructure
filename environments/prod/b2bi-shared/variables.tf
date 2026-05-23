variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "prod"
}

variable "profile_name" {
  description = "B2B DI Profile name"
  type        = string
}

variable "profile_business_name" {
  description = "Business name for the B2BI profile"
  type        = string
}

variable "profile_email" {
  description = "Contact email for EDI operations"
  type        = string
}

variable "profile_phone" {
  description = "Contact phone number"
  type        = string
}

variable "profile_logging" {
  description = "Enable CloudWatch logging for B2BI"
  type        = string
  default     = "ENABLED"
  validation {
    condition     = contains(["ENABLED", "DISABLED"], var.profile_logging)
    error_message = "Profile logging must be ENABLED or DISABLED."
  }
}
