# Backend configuration for remote state storage
# The following values should be provided via -backend-config flags or a .tfbackend file:
#   bucket         = "your-s3-bucket-name"
#   region         = "your-aws-region"
#   dynamodb_table = "your-dynamodb-table-name"
# Example: terraform init -backend-config="bucket=YOUR_BUCKET_NAME" -backend-config="region=YOUR_REGION" -backend-config="dynamodb_table=YOUR_TABLE"
terraform {
  backend "s3" {
    key     = "keycloak-prod/terraform.tfstate"
    encrypt = true
  }
}
