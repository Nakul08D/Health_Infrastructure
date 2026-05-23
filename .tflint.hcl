# TFLint configuration for Terraform code quality

plugin "aws" {
  enabled = true
  version = "0.29.0"
  source  = "github.com/terraform-linters/tflint-ruleset-aws"
}

config {
  # Enable all rules by default
  module = true
  force = false
}

# AWS-specific rules
rule "aws_instance_invalid_type" {
  enabled = true
}

rule "aws_instance_previous_type" {
  enabled = true
}

rule "aws_s3_bucket_name" {
  enabled = true
}

# Terraform naming conventions
rule "terraform_naming_convention" {
  enabled = true
  format  = "snake_case"
}

# Require documentation
rule "terraform_documented_variables" {
  enabled = true
}

rule "terraform_documented_outputs" {
  enabled = true
}

# Security rules
rule "terraform_required_version" {
  enabled = false  # We use provider version constraints instead
}

rule "terraform_required_providers" {
  enabled = true
}

rule "terraform_standard_module_structure" {
  enabled = true
}

rule "terraform_unused_declarations" {
  enabled = true
}

rule "terraform_unused_required_providers" {
  enabled = true
}
