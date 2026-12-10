provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "eks-tf-state-ecomm-821444936369" {
  bucket = "eks-tf-state-bucket-821444936369"
  lifecycle {
    prevent_destroy = false
  }
}

resource "aws_dynamodb_table" "basic-dynamodb-table" {
  name         = "tf-eks-state-locks"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "LockID"

  attribute {
    name = "LockID"
    type = "S"
  }
}
