# Lab 12: AWS resources the in-cluster controllers need.
# The controllers themselves are installed with Helm from the server.

# Karpenter: controller IAM role (Pod Identity, kube-system/karpenter),
# node IAM role + access entry, SQS interruption queue and EventBridge rules
module "karpenter" {
  source  = "terraform-aws-modules/eks/aws//modules/karpenter"
  version = "21.30.2"

  cluster_name = module.eks.cluster_name

  # Fixed names so the Helm values and the EC2NodeClass can be typed by hand
  queue_name                    = var.cluster_name
  node_iam_role_use_name_prefix = false
  node_iam_role_name            = "${var.cluster_name}-karpenter-node"

  node_iam_role_additional_policies = {
    AmazonSSMManagedInstanceCore = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
  }

  # The controller policy is larger than a standalone IAM policy allows
  # (apply failed with "LimitExceeded: Cannot exceed quota for PolicySize: 6144", 2026-12-03).
  # Put it on the role as an inline policy instead (limit 10,240 characters).
  enable_inline_policy = true
}

# AWS Load Balancer Controller: IAM role with the controller policy,
# linked to kube-system/aws-load-balancer-controller by Pod Identity
module "aws_lb_controller_pod_identity" {
  source  = "terraform-aws-modules/eks-pod-identity/aws"
  version = "2.11.0"

  name                            = "${var.cluster_name}-aws-lbc"
  attach_aws_lb_controller_policy = true

  associations = {
    this = {
      cluster_name    = module.eks.cluster_name
      namespace       = "kube-system"
      service_account = "aws-load-balancer-controller"
    }
  }
}
