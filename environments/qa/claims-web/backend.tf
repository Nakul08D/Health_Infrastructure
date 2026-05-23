# Backend configuration for remote state storage
terraform {
  backend "s3" {
    bucket         = "terraform-state-bucket-dev1925"
    key            = "qa/claims-web/terraform.tfstate"
    region         = "us-east-2"
    encrypt        = true
    dynamodb_table = "terraform-locks-dev"
  }
}
