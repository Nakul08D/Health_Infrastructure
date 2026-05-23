terraform {
  required_version = ">= 1.0"

  required_providers {
    awscc = {
      source  = "hashicorp/awscc"
      version = "~> 1.0"
    }
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "awscc" {
  region = var.aws_region
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Environment = var.environment
      Application = "b2bi-scripius-834"
      ManagedBy   = "Terraform"
    }
  }
}
