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
  # The "sub" claim GitHub actually sent on 2026-11-30 carried the owner and
  # repository IDs: repo:Lumiela@124135528/openlocker@1472791649:pull_request
  # (seen in CloudTrail, AssumeRoleWithWebIdentity -> userIdentity.userName).
  # The plain "Lumiela/openlocker" form was rejected. Check CloudTrail again
  # if GitHub changes the format.
  description = "owner@id/name@id of the repository that may assume the roles, as it appears in the OIDC sub claim"
  type        = string
  default     = "Lumiela@124135528/openlocker@1472791649"
}
