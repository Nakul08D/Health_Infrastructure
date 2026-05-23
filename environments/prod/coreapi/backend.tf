terraform {
  backend "s3" {
    key     = "coreapi-prod/terraform.tfstate"
    encrypt = true
  }
}
