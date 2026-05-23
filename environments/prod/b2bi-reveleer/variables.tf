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

variable "prefix_837p" {
  description = "Resource name prefix for 837P resources"
  type        = string
}

variable "prefix_837i" {
  description = "Resource name prefix for 837I resources"
  type        = string
}

variable "prefix_834" {
  description = "Resource name prefix for 834 resources"
  type        = string
}

variable "s3_bucket_name" {
  description = "S3 bucket for EDI file exchange"
  type        = string
  default     = "qhs-xfer-prod"
}

variable "s3_837p_input_key" {
  description = "S3 prefix for inbound 837P files"
  type        = string
  default     = "reveleer/inbound/837P/input/"
}

variable "s3_837p_output_key" {
  description = "S3 prefix for validated 837P output"
  type        = string
  default     = "reveleer/inbound/837P/output/"
}

variable "s3_837i_input_key" {
  description = "S3 prefix for inbound 837I files"
  type        = string
  default     = "reveleer/inbound/837I/input/"
}

variable "s3_837i_output_key" {
  description = "S3 prefix for validated 837I output"
  type        = string
  default     = "reveleer/inbound/837I/output/"
}

variable "s3_834_input_key" {
  description = "S3 prefix for inbound 834 enrollment files"
  type        = string
  default     = "reveleer/inbound/834/input/"
}

variable "s3_834_output_key" {
  description = "S3 prefix for validated 834 enrollment output"
  type        = string
  default     = "reveleer/inbound/834/output/"
}

variable "partnership_name" {
  description = "Partnership name with Reveleer"
  type        = string
}

variable "partnership_email" {
  description = "Reveleer contact email"
  type        = string
  default     = "edi@reveleer.com"
}

variable "validate_edi" {
  description = "Enable strict EDI validation via JSONATA transformer"
  type        = bool
  default     = true
}
