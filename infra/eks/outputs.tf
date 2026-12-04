output "cluster_name" {
  value = module.eks.cluster_name
}

output "region" {
  value = var.region
}

output "vpc_id" {
  value = module.vpc.vpc_id
}

output "karpenter_queue_name" {
  value = module.karpenter.queue_name
}

output "karpenter_node_role_name" {
  value = module.karpenter.node_iam_role_name
}

# Lab 13. No endpoint or secret ARN here (they carry account details);
# the server reads them with the AWS CLI instead.
output "db_identifier" {
  value = aws_db_instance.this.identifier
}

output "db_conn_secret_name" {
  value = aws_secretsmanager_secret.db_conn.name
}
