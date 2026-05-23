variable "aws_region" {
  description = "AWS region to use"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Deployment environment name (e.g., dev, staging, prod)"
  type        = string
  default     = "prod"
}

variable "aws_profile" {
  description = "AWS CLI profile to use"
  type        = string
  default     = "default"
}

variable "vpc_id" {
  description = "Target VPC ID where the NAT gateway and subnets will be created"
  type        = string
}

variable "public_subnet_id" {
  description = "Public subnet ID where the NAT gateway should reside"
  type        = string
}

variable "nat_eip_allocation_id" {
  description = "Existing Elastic IP allocation ID to attach to the NAT gateway"
  type        = string
}

variable "availability_zones" {
  description = "AZs for private subnets (order must match private_subnet_cidrs)"
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b", "us-east-1c", "us-east-1d", "us-east-1e", "us-east-1f"]
}

variable "private_subnet_cidrs" {
  description = "CIDR blocks for private subnets (non-overlapping within VPC)"
  type        = list(string)
  default = [
    "10.0.7.0/24",
    "10.0.8.0/24",
    "10.0.9.0/24",
    "10.0.10.0/24",
    "10.0.11.0/24",
    "10.0.12.0/24"
  ]
}

variable "task_execution_role_name" {
  description = "Name of the ECS task execution IAM role (shared)"
  type        = string
  default     = "ecsTaskExecutionRole-prod"
}

variable "enable_networking" {
  description = "Enable creation of NAT, private subnets, routes, and associations"
  type        = bool
  default     = true
}

variable "enable_associations" {
  description = "Enable route table associations for private subnets"
  type        = bool
  default     = true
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

variable "zelis_prod_sftp_config" {
  description = "SFTP configuration for Zelis Production"
  type = object({
    host     = string
    username = string
    password = string
    port     = string
  })
  sensitive = true
}

variable "qhs_xfer_restricted_role_arn" {
  description = "ARN of the IAM role allowed to put objects and list the qhs-xfer-prod bucket"
  type        = string
  default     = "arn:aws:iam::529088256236:role/qhs-xfer-restricted-role"
}

variable "qualexa_staff_user_arn" {
  description = "ARN of the qualexa-staff IAM user with read access to qhs-xfer-prod bucket"
  type        = string
  default     = "arn:aws:iam::529088256236:user/qualexa-staff"
}
############################
## AWS Transfer Family    ##
## (SFTP Endpoint)        ##
############################

variable "enable_transfer_family_sftp" {
  description = "Enable AWS Transfer Family SFTP endpoint for partner file transfers"
  type        = bool
  default     = true
}

variable "transfer_family_endpoint_type" {
  description = "Type of Transfer Family endpoint (VPC or PUBLIC)"
  type        = string
  default     = "VPC"

  validation {
    condition     = contains(["VPC", "PUBLIC"], var.transfer_family_endpoint_type)
    error_message = "transfer_family_endpoint_type must be VPC or PUBLIC"
  }
}

variable "transfer_family_vpc_subnet_ids" {
  description = "Subnet IDs for VPC-hosted Transfer Family endpoint (required if endpoint_type is VPC)"
  type        = list(string)
  default     = []
}

variable "transfer_family_security_group_ids" {
  description = "Security group IDs for Transfer Family endpoint (will be created if not provided)"
  type        = list(string)
  default     = []
}

variable "transfer_family_enable_logging" {
  description = "Enable CloudWatch logging for Transfer Family SFTP endpoint"
  type        = bool
  default     = true
}

variable "transfer_family_log_retention_days" {
  description = "CloudWatch log retention period in days"
  type        = number
  default     = 30
}

############################
## App Log Archive        ##
############################

variable "log_archive_retention_days" {
  description = "Object Lock COMPLIANCE retention in days for app log archive (HIPAA min 2190=6yr; CA CMIA requires 2555=7yr)"
  type        = number
  default     = 2555
}

############################
## Transfer Family SFTP    ##
## Users Configuration     ##
############################

variable "transfer_family_qualexa_staff_password" {
  description = "Password for the qualexa-staff SFTP user. Set via AWS CLI after user creation: aws transfer set-user-password --server-id <server-id> --user-name qualexa-staff --password '<password>'"
  type        = string
  sensitive   = true
  default     = ""
}

variable "transfer_family_baldwin_county_password" {
  description = "Password for the baldwin-county SFTP user (restricted to baldwin-county/ folder in qhs-xfer-prod). Set in tfvars."
  type        = string
  sensitive   = true
  default     = ""
}
