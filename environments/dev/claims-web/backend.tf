# Backend configuration for remote state storage
# This should be initialized with: terraform init -backend-config="bucket=YOUR_BUCKET_NAME"
terraform {
  backend "s3" {
    bucket         = "terraform-state-bucket-dev1925"
    key            = "claims-web/terraform.tfstate"
    region         = "us-east-2"
    encrypt        = true
    dynamodb_table = "terraform-locks-dev"
  }
}
