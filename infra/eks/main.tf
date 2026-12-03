module "vpc" {
# lab 12: no-op change to check that the PR plan shows no changes
  source = "terraform-aws-modules/vpc/aws"
  # Exact version tested in lab 10 and 11 (modules are not recorded in .terraform.lock.hcl)
  version = "6.9.0"

  name = var.cluster_name
  cidr = "10.10.0.0/16"
  azs  = ["${var.region}a", "${var.region}c"]

  # Public subnets only, no NAT gateway (cheaper for a one-day lab)
  public_subnets          = ["10.10.1.0/24", "10.10.2.0/24"]
  map_public_ip_on_launch = true
  enable_nat_gateway      = false

  public_subnet_tags = {
    # AWS Load Balancer Controller puts internet-facing ALBs in these subnets
    "kubernetes.io/role/elb" = 1
    # Karpenter launches new nodes in these subnets
    "karpenter.sh/discovery" = var.cluster_name
  }
}

module "eks" {
  source = "terraform-aws-modules/eks/aws"
  # Exact version tested in lab 10 and 11. Upgrade = change this + terraform init -upgrade + plan, in a PR
  version = "21.30.2"

  name               = var.cluster_name
  kubernetes_version = "1.36"

  endpoint_public_access = true

  # Lab 11 lesson: "true" adds whoever runs Terraform as admin. The PR plan runs
  # as the plan role and the merge apply as the apply role, so every PR plan
  # wanted to replace the creator entry. Name the admins explicitly instead.
  enable_cluster_creator_admin_permissions = false

  access_entries = {
    # GitHub Actions apply role: creates, changes and destroys the cluster
    apply = {
      principal_arn = var.apply_role_arn
      policy_associations = {
        admin = {
          policy_arn = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
          access_scope = {
            type = "cluster"
          }
        }
      }
    }
    # My IAM user, so kubectl and helm work from the server
    admin = {
      principal_arn = var.admin_principal_arn
      policy_associations = {
        admin = {
          policy_arn = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
          access_scope = {
            type = "cluster"
          }
        }
      }
    }
  }

  # Same reason: when empty, the module uses the caller as KMS key admin
  kms_key_administrators = [var.apply_role_arn]

  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.vpc.public_subnets

  # Karpenter finds the security group for new nodes by this tag
  node_security_group_tags = {
    "karpenter.sh/discovery" = var.cluster_name
  }

  addons = {
    coredns                = {}
    kube-proxy             = {}
    eks-pod-identity-agent = { before_compute = true }
    vpc-cni                = { before_compute = true }
    aws-ebs-csi-driver     = {}
    # HPA reads CPU from metrics-server. Lab 11 lesson: preserve = true (module
    # default) left the Pods behind when the add-on was removed.
    metrics-server = { preserve = false }
  }

  # Fixed nodes for system Pods (CoreDNS, controllers). Karpenter adds the rest.
  eks_managed_node_groups = {
    default = {
      ami_type       = "AL2023_x86_64_STANDARD"
      instance_types = ["t3.medium"]
      min_size       = 2
      max_size       = 2
      desired_size   = 2
    }
  }
}

# IAM role for the EBS CSI driver (EKS Pod Identity)
resource "aws_iam_role" "ebs_csi" {
  name = "${var.cluster_name}-ebs-csi"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "pods.eks.amazonaws.com" }
      Action    = ["sts:AssumeRole", "sts:TagSession"]
    }]
  })
}

resource "aws_iam_role_policy_attachment" "ebs_csi" {
  role       = aws_iam_role.ebs_csi.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonEBSCSIDriverPolicy"
}

resource "aws_eks_pod_identity_association" "ebs_csi" {
  cluster_name    = module.eks.cluster_name
  namespace       = "kube-system"
  service_account = "ebs-csi-controller-sa"
  role_arn        = aws_iam_role.ebs_csi.arn
}
