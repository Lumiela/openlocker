# Bootstrap: resources the EKS pipeline needs before it can run.
# Run once from the server with a personal access key (local state on the server).
terraform {
  required_version = ">= 1.10"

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
      Project   = "openlocker-lab11"
      ManagedBy = "terraform"
    }
  }
}
