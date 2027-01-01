# Run once by hand, after bootstrap/. It gives GitHub Actions its AWS access,
# so the pipeline itself must not be able to change it.

terraform {
  required_version = ">= 1.10.0"

  # Same bucket as the main stack, different key. See the README.
  backend "s3" {}

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = var.region
}
