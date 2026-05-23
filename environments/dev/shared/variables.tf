variable "aws_region" {
  description = "AWS region to use"
  type        = string
  default     = "us-east-2"
}

variable "b2bi_reveleer_profile_id" {
  description = "B2BI profile ID for the Reveleer integration (used in S3 bucket policy SourceArn)"
  type        = string
}

variable "environment" {
  description = "Deployment environment name (e.g., dev, staging, prod)"
  type        = string
  default     = "dev"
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
  default     = ["us-east-2a", "us-east-2b", "us-east-2c"]
}

variable "private_subnet_cidrs" {
  description = "CIDR blocks for private subnets (non-overlapping within VPC)"
  type        = list(string)
  default = [
    "172.31.64.0/20",
    "172.31.80.0/20",
    "172.31.96.0/20"
  ]
}

variable "task_execution_role_name" {
  description = "Name of the ECS task execution IAM role (shared)"
  type        = string
  default     = "ecsTaskExecutionRole"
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

variable "enable_grafana" {
  description = "Enable AWS Managed Grafana workspace"
  type        = bool
  default     = true
}

variable "grafana_workspace_name" {
  description = "Name of the AWS Managed Grafana workspace"
  type        = string
  default     = "qualexa-grafana-dev"
}

variable "grafana_workspace_description" {
  description = "Description for the AWS Managed Grafana workspace"
  type        = string
  default     = "Shared Grafana workspace for dev applications"
}

variable "grafana_account_access_type" {
  description = "Account access type for the Grafana workspace (CURRENT_ACCOUNT or ORGANIZATION)"
  type        = string
  default     = "CURRENT_ACCOUNT"
}

variable "grafana_authentication_providers" {
  description = "Authentication providers for the Grafana workspace (e.g. AWS_SSO, SAML)"
  type        = list(string)
  default     = ["SAML"]
}

variable "grafana_permission_type" {
  description = "Permission type for the Grafana workspace (SERVICE_MANAGED or CUSTOMER_MANAGED)"
  type        = string
  default     = "SERVICE_MANAGED"
}

variable "grafana_data_sources" {
  description = "Data sources to enable in the Grafana workspace"
  type        = list(string)
  default     = ["CLOUDWATCH", "XRAY"]
}
