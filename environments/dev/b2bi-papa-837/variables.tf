variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-2"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "dev"
}

variable "terraform_state_bucket" {
  description = "S3 bucket for Terraform state"
  type        = string
  default     = "terraform-state-bucket-dev1925"
}

# Naming
variable "prefix" {
  description = "Resource name prefix for 837P resources"
  type        = string
}

# S3 Configuration
variable "s3_bucket_name" {
  description = "S3 bucket for EDI file exchange"
  type        = string
  default     = "qhs-xfer"
}

variable "s3_837p_input_key" {
  description = "S3 prefix for inbound 837P files"
  type        = string
  default     = "papa/inbound/837P/input/"
}

variable "s3_837p_output_key" {
  description = "S3 prefix for validated 837P output"
  type        = string
  default     = "papa/inbound/837P/output/"
}

# Partnership Configuration
variable "partnership_name" {
  description = "Partnership name with PAPA"
  type        = string
}

variable "partnership_email" {
  description = "PAPA contact email"
  type        = string
  default     = "edi@papa.com"
}

# EDI Configuration
variable "validate_edi" {
  description = "Enable strict EDI validation via JSONATA transformer"
  type        = bool
  default     = true
}
