terraform {
  required_version = ">= 1.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region  = var.aws_region
  profile = "default" # Use the default AWS CLI profile

  default_tags {
    tags = {
      Project     = "directory-web"
      Environment = var.environment
      ManagedBy   = "Terraform"
    }
  }
}
