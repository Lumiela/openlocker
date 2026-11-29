# These contain the account number. Do not capture or paste them anywhere but GitHub secrets.
output "plan_role_arn" {
  value = aws_iam_role.plan.arn
}

output "apply_role_arn" {
  value = aws_iam_role.apply.arn
}

output "state_bucket" {
  value = aws_s3_bucket.tfstate.bucket
}
