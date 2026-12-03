# Lab 13: the app database moves out of the cluster to Amazon RDS,
# and the password lives only in AWS Secrets Manager.
#
#   RDS PostgreSQL 17 (private, no public IP)
#     password: generated and kept by RDS in Secrets Manager (manage_master_user_password)
#   Secrets Manager "<cluster>/db-conn": host, port, dbname (not secret, but kept next to it)
#   External Secrets Operator (installed with Helm from the server)
#     reads both secrets with its own IAM role (EKS Pod Identity)
#     and writes the Kubernetes Secret "openlocker-db" that the app already uses.

# 1. Network: the DB sits in the same VPC as the cluster.
#    Public subnets only (no NAT in this lab), but publicly_accessible = false
#    means RDS gives it no public IP, so it is reachable only from inside the VPC.
resource "aws_db_subnet_group" "this" {
  name       = var.cluster_name
  subnet_ids = module.vpc.public_subnets
}

resource "aws_security_group" "rds" {
  name        = "${var.cluster_name}-rds"
  description = "PostgreSQL from EKS nodes only"
  vpc_id      = module.vpc.vpc_id
}

# Pods use their node's network interface, so allow the node security group.
resource "aws_vpc_security_group_ingress_rule" "rds_from_nodes" {
  security_group_id            = aws_security_group.rds.id
  referenced_security_group_id = module.eks.node_security_group_id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  description                  = "EKS node security group"
}

# Same rule for the cluster primary security group (EKS creates it and may put it on nodes too)
resource "aws_vpc_security_group_ingress_rule" "rds_from_cluster" {
  security_group_id            = aws_security_group.rds.id
  referenced_security_group_id = module.eks.cluster_primary_security_group_id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  description                  = "EKS cluster primary security group"
}

# 2. The database
resource "aws_db_instance" "this" {
  identifier     = var.cluster_name
  engine         = "postgres"
  engine_version = var.db_engine_version
  instance_class = var.db_instance_class

  allocated_storage = 20
  storage_type      = "gp3"
  storage_encrypted = true

  db_name  = "openlocker"
  username = "openlocker"

  # RDS makes the password and stores it in Secrets Manager (secret "rds!db-…").
  # Nobody types or sees it: not in Git, not in Terraform state, not on screen.
  manage_master_user_password = true

  db_subnet_group_name   = aws_db_subnet_group.this.name
  vpc_security_group_ids = [aws_security_group.rds.id]
  publicly_accessible    = false
  multi_az               = false

  # One-day lab: no backups, no final snapshot, deletable.
  # Real use: backup_retention_period >= 7, deletion_protection = true, final snapshot on.
  backup_retention_period  = 0
  delete_automated_backups = true
  skip_final_snapshot      = true
  deletion_protection      = false
  apply_immediately        = true
}

# 3. Connection details for External Secrets (host and port are known only after apply)
resource "aws_secretsmanager_secret" "db_conn" {
  name        = "${var.cluster_name}/db-conn"
  description = "OpenLocker DB host, port and name (password is in the RDS-managed secret)"

  # Delete at once on destroy, so the same name can be made again next time.
  # Default is a 30-day recovery window that blocks the name.
  recovery_window_in_days = 0
}

resource "aws_secretsmanager_secret_version" "db_conn" {
  secret_id     = aws_secretsmanager_secret.db_conn.id
  secret_string = jsonencode({
    host   = aws_db_instance.this.address
    port   = tostring(aws_db_instance.this.port)
    dbname = aws_db_instance.this.db_name
  })
}

# 4. IAM role for External Secrets Operator (EKS Pod Identity, same pattern as ebs_csi in main.tf).
#    Read-only, and only these two secrets.
resource "aws_iam_role" "external_secrets" {
  name = "${var.cluster_name}-external-secrets"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "pods.eks.amazonaws.com" }
      Action    = ["sts:AssumeRole", "sts:TagSession"]
    }]
  })
}

resource "aws_iam_role_policy" "external_secrets" {
  name = "read-openlocker-db-secrets"
  role = aws_iam_role.external_secrets.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "secretsmanager:GetSecretValue",
        "secretsmanager:DescribeSecret",
      ]
      Resource = [
        aws_db_instance.this.master_user_secret[0].secret_arn,
        aws_secretsmanager_secret.db_conn.arn,
      ]
    }]
  })
}

# The Helm chart is installed with namespace external-secrets and
# serviceAccount.name=external-secrets (manual chapter 8). Names must match.
resource "aws_eks_pod_identity_association" "external_secrets" {
  cluster_name    = module.eks.cluster_name
  namespace       = "external-secrets"
  service_account = "external-secrets"
  role_arn        = aws_iam_role.external_secrets.arn
}
