terraform {
  backend "s3" {
    key     = "data-pipelines-python-prod/terraform.tfstate"
    encrypt = true
  }
}
