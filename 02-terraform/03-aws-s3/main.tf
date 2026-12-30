terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = "eu-central-1"
  profile = "rahul-admin"
}

resource "aws_s3_bucket" "uploads" {
  bucket_prefix = "learn-terraform-"
  force_destroy = true
}

resource "aws_s3_bucket_versioning" "uploads" {
  bucket = aws_s3_bucket.uploads.id

  versioning_configuration {
    status = "Enabled"
  }
}



data "aws_caller_identity" "me" {}

output "who_am_i" {
  value = data.aws_caller_identity.me.arn
}