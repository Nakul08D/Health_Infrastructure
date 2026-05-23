terraform {
  backend "s3" {
    key     = "b2bi-shared-prod/terraform.tfstate"
    encrypt = true
  }
}
