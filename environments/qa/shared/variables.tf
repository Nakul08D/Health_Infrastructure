variable "aws_region" {
  description = "AWS region to use"
  type        = string
  default     = "us-west-1"
}

variable "environment" {
  description = "Deployment environment name (e.g., dev, qa, prod)"
  type        = string
  default     = "qa"
}

variable "vpc_id" {
  description = "Target VPC ID for QA resources"
  type        = string
  default     = "vpc-09cd8663c2b84b41f"
}

variable "task_execution_role_name" {
  description = "Name of the ECS task execution IAM role (shared)"
  type        = string
  default     = "ecsTaskExecutionRole-qa"
}

variable "smtp_config" {
  description = "SMTP configuration for Office 365 (Qualexa Healthcare)"
  type = object({
    username = string
    password = string
    host     = string
    port     = string
  })
  sensitive = true
}

variable "sftp_config" {
  description = "SFTP configuration for Nations Benefits"
  type = object({
    username = string
    password = string
    host     = string
    port     = string
  })
  sensitive = true
}

variable "greenback_health_sftp_config" {
  description = "SFTP configuration for Greenback Health"
  type = object({
    host     = string
    username = string
    password = string
    port     = string
  })
  sensitive = true
}

variable "connecture_cms_key_config" {
  description = "Connecture CMS API configuration"
  type = object({
    API_KEY    = string
    SECRET_KEY = string
  })
  sensitive = true
}

variable "sunfire_sftp_config" {
  description = "SFTP configuration for Sunfire"
  type = object({
    hostname = string
    username = string
    password = string
  })
  sensitive = true
}

variable "nomi_sftp_config" {
  description = "SFTP configuration for Nomi Card ID"
  type = object({
    username   = string
    host       = string
    port       = string
    privateKey = string
  })
  sensitive = true
}

variable "cas_benefits_sftp_credentials" {
  description = "SFTP credentials for CAS Benefits access"
  type = object({
    AGENT    = string
    HOST     = string
    PORT     = string
    PASSWORD = string
  })
  sensitive = true
}

variable "sds_ftp_config" {
  description = "FTP configuration for Smart Data Solutions (SDS)"
  type = object({
    HOST     = string
    USERNAME = string
    PASSWORD = string
    PORT     = string
  })
  sensitive = true
}

variable "akos_md_sftp_config" {
  description = "SFTP configuration for AKOS MD"
  type = object({
    host     = string
    username = string
    password = string
    port     = string
  })
  sensitive = true
}

variable "medxoom_sftp_config" {
  description = "SFTP configuration for Medxoom"
  type = object({
    host     = string
    username = string
    password = string
    port     = string
  })
  sensitive = true
}

variable "amps_sftp_config" {
  description = "SFTP configuration for AMPS (Advanced Pricing)"
  type = object({
    host     = string
    username = string
    password = string
    port     = string
  })
  sensitive = true
}

variable "avesis_sftp_config" {
  description = "SFTP configuration for Avesis"
  type = object({
    host     = string
    username = string
    password = string
    port     = string
  })
  sensitive = true
}

variable "baseload_ftp_config" {
  description = "FTP configuration for Baseload"
  type = object({
    host     = string
    username = string
    password = string
    port     = string
  })
  sensitive = true
}

variable "capital_rx_sftp_config" {
  description = "SFTP configuration for CapitalRx"
  type = object({
    host     = string
    username = string
    password = string
    port     = string
  })
  sensitive = true
}

variable "cedar_gate_sftp_config" {
  description = "SFTP configuration for Cedar Gate"
  type = object({
    host     = string
    username = string
    password = string
    port     = string
  })
  sensitive = true
}

variable "cervey_sftp_config" {
  description = "SFTP configuration for Cervey"
  type = object({
    host     = string
    username = string
    password = string
    port     = string
  })
  sensitive = true
}

variable "connecture_drx_sftp_config" {
  description = "SFTP configuration for Connecture (DRx)"
  type = object({
    host     = string
    username = string
    password = string
    port     = string
  })
  sensitive = true
}

variable "ebenefits_sftp_config" {
  description = "SFTP configuration for eBenefits"
  type = object({
    host     = string
    username = string
    password = string
    port     = string
  })
  sensitive = true
}

variable "health_delegates_sftp_config" {
  description = "SFTP configuration for Health Delegates"
  type = object({
    host     = string
    username = string
    password = string
    port     = string
  })
  sensitive = true
}

variable "medwatch_sftp_config" {
  description = "SFTP configuration for Medwatch"
  type = object({
    host     = string
    username = string
    password = string
    port     = string
  })
  sensitive = true
}

variable "multiplan_sftp_config" {
  description = "SFTP configuration for MultiPlan"
  type = object({
    host     = string
    username = string
    password = string
    port     = string
  })
  sensitive = true
}

variable "payer_compass_sftp_config" {
  description = "SFTP configuration for Payer Compass"
  type = object({
    host     = string
    username = string
    password = string
    port     = string
  })
  sensitive = true
}

variable "qualexa_sftp_config" {
  description = "SFTP configuration for Qualexa internal access"
  type = object({
    host     = string
    username = string
    password = string
    port     = string
  })
  sensitive = true
}

variable "scripius_all_other_sftp_config" {
  description = "SFTP configuration for Scripius (All Other)"
  type = object({
    host     = string
    username = string
    password = string
    port     = string
  })
  sensitive = true
}

variable "scripius_elig_sftp_config" {
  description = "SFTP configuration for Scripius (Eligibility)"
  type = object({
    host     = string
    username = string
    password = string
    port     = string
  })
  sensitive = true
}

variable "stone_mtn_sftp_config" {
  description = "SFTP configuration for Stone Mountain"
  type = object({
    host     = string
    username = string
    password = string
    port     = string
  })
  sensitive = true
}

variable "welldyne_sftp_config" {
  description = "SFTP configuration for Welldyne"
  type = object({
    host     = string
    username = string
    password = string
    port     = string
  })
  sensitive = true
}

variable "zelis_connecture_sftp_config" {
  description = "SFTP configuration for Zelis Connecture"
  type = object({
    host     = string
    username = string
    password = string
    port     = string
  })
  sensitive = true
}

variable "zelis_test_sftp_config" {
  description = "SFTP configuration for Zelis Test"
  type = object({
    host     = string
    username = string
    password = string
    port     = string
  })
  sensitive = true
}
