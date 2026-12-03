variable "region" {
  type    = string
  default = "ap-northeast-2"
}

variable "owner" {
  description = "Owner tag value. CI: GitHub secret TF_OWNER (masked in logs)"
  type        = string
}

variable "admin_principal_arn" {
  description = "IAM user ARN that may use kubectl on the cluster. CI: GitHub secret TF_ADMIN_PRINCIPAL_ARN"
  type        = string
}

variable "apply_role_arn" {
  description = "GitHub Actions apply role ARN (cluster admin and KMS key admin). CI: GitHub secret AWS_APPLY_ROLE_ARN"
  type        = string
}

variable "project" {
  type    = string
  default = "openlocker-lab12"
}

variable "cluster_name" {
  type    = string
  default = "openlocker-lab12"
}
