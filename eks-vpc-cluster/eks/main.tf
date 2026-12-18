module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 20.0"

  cluster_name    = var.cluster_name
  cluster_version = var.cluster_version

  cluster_upgrade_policy = {
    support_type = "STANDARD"
  }

  cluster_endpoint_public_access           = true
  enable_cluster_creator_admin_permissions = true

  cloudwatch_log_group_retention_in_days = 1
  kms_key_deletion_window_in_days        = 7

  vpc_id                   = data.terraform_remote_state.vpc.outputs.vpc_id
  subnet_ids               = data.terraform_remote_state.vpc.outputs.private_subnets
  control_plane_subnet_ids = data.terraform_remote_state.vpc.outputs.private_subnets

  cluster_addons = {
    coredns                = {}
    eks-pod-identity-agent = {}
    kube-proxy             = {}
    vpc-cni                = {}
  }

  eks_managed_node_group_defaults = {
    ami_type       = "AL2023_x86_64_STANDARD"
    instance_types = var.cpu_node_instance_types
  }

  eks_managed_node_groups = {
    cpu-nodes = {
      ami_type       = "AL2023_x86_64_STANDARD"
      instance_types = var.cpu_node_instance_types

      min_size     = var.cpu_node_min_size
      max_size     = var.cpu_node_max_size
      desired_size = var.cpu_node_desired_size

      labels = {
        workload = "cpu"
      }
    }

    gpu-nodes = {
      ami_type       = "AL2023_x86_64_STANDARD"
      instance_types = var.gpu_node_instance_types

      min_size     = var.gpu_node_min_size
      max_size     = var.gpu_node_max_size
      desired_size = var.gpu_node_desired_size

      labels = {
        workload    = "gpu"
        accelerator = "simulated-gpu"
      }

      taints = {
        gpu = {
          key    = "workload"
          value  = "gpu"
          effect = "NO_SCHEDULE"
        }
      }
    }
  }

  tags = {
    Environment = var.environment
    Terraform   = "true"
  }
}
