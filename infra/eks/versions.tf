terraform {
  required_version = ">= 1.10"

  # Remote state in S3 (made by infra/bootstrap).
  # The bucket name is given at init time:
  #   terraform init -backend-config="bucket=<state bucket>"
  backend "s3" {
    key          = "openlocker/eks/terraform.tfstate"
    region       = "ap-northeast-2"
    use_lockfile = true
    encrypt      = true
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.59"
    }
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Owner     = var.owner
      Project   = var.project
      ManagedBy = "terraform"
    }
  }
}
