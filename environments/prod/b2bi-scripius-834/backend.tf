terraform {
  backend "s3" {
    bucket         = "terraform-state-bucket-dev1925"
    key            = "b2bi-scripius-834/terraform.tfstate"
    region         = "us-east-2"
    dynamodb_table = "terraform-locks-prod"
    encrypt        = true
  }
}
