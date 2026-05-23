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

# Naming
variable "prefix" {
  description = "Resource name prefix"
  type        = string
  default     = "Avesis-834"
}

# S3 Configuration
variable "s3_bucket_name" {
  description = "S3 bucket for EDI file exchange"
  type        = string
  default     = "qhs-xfer-prod"
}

variable "s3_input_key" {
  description = "S3 prefix for inbound 834 files"
  type        = string
  default     = "avesis/inbound/834/input/"
}

variable "s3_output_key" {
  description = "S3 prefix for validated 834 output"
  type        = string
  default     = "avesis/inbound/834/output/"
}

# Partnership Configuration
variable "partnership_name" {
  description = "Partnership name with Avesis for 834"
  type        = string
}

variable "partnership_email" {
  description = "Avesis contact email"
  type        = string
  default     = "edi@avesis.com"
}

# EDI Configuration
variable "validate_edi" {
  description = "Enable strict EDI validation via JSONATA transformer"
  type        = bool
  default     = true
}
