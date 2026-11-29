variable "region" {
  type    = string
  default = "ap-northeast-2"
}

variable "owner" {
  description = "Owner tag value (terraform.tfvars on the server, not in Git)"
  type        = string
}

variable "state_bucket_name" {
  description = "S3 bucket for the EKS Terraform state. Globally unique (terraform.tfvars on the server)"
  type        = string
}

variable "github_repo" {
  description = "owner/name of the repository that may assume the roles"
  type        = string
  default     = "Lumiela/openlocker"
}
