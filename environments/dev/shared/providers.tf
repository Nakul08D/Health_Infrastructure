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
  profile = "default"

  default_tags {
    tags = {
      Project     = "shared"
      Environment = var.environment
      ManagedBy   = "terraform"
    }
  }
}

provider "aws" {
  alias   = "us_west_1"
  region  = "us-west-1"
  profile = "default"

  default_tags {
    tags = {
      Project     = "shared"
      Environment = var.environment
      ManagedBy   = "terraform"
    }
  }
}
