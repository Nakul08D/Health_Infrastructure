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

variable "terraform_state_bucket" {
  description = "S3 bucket for Terraform state"
  type        = string
  default     = "terraform-state-bucket-dev1925"
}

variable "prefix" {
  description = "Resource name prefix"
  type        = string
}

variable "s3_bucket_name" {
  description = "S3 bucket for EDI file exchange"
  type        = string
  default     = "qhs-xfer-prod"
}

variable "s3_input_key" {
  description = "S3 prefix for inbound 834 files"
  type        = string
  default     = "scripius/inbound/834/input/"
}

variable "s3_output_key" {
  description = "S3 prefix for validated 834 output"
  type        = string
  default     = "scripius/inbound/834/output/"
}

variable "partnership_name" {
  description = "Partnership name with Scripius for 834"
  type        = string
}

variable "partnership_email" {
  description = "Scripius contact email"
  type        = string
  default     = "edi@scripius.com"
}

variable "validate_edi" {
  description = "Enable strict EDI validation via JSONATA transformer"
  type        = bool
  default     = true
}
