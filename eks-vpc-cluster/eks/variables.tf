variable "aws_region" {
  description = "AWS region where VPC and EKS cluster are deployed"
  type        = string
  default     = "eu-north-1"
}

variable "aws_profile" {
  description = "Optional AWS CLI profile name (null uses default credentials or AWS_PROFILE env var)"
  type        = string
  default     = null
  nullable    = true
}

variable "state_bucket" {
  description = "S3 bucket name storing the VPC Terraform remote state"
  type        = string
  default     = "mlops-tfstate-econolic"
}

variable "vpc_state_key" {
  description = "S3 object key for the VPC Terraform state file"
  type        = string
  default     = "vpc/terraform.tfstate"
}

variable "cluster_name" {
  description = "Name of the Amazon EKS cluster"
  type        = string
  default     = "goit-mlops-eks"
}

variable "cluster_version" {
  description = "Kubernetes version for the EKS control plane (Standard Support version)"
  type        = string
  default     = "1.35"
}

variable "cpu_node_instance_types" {
  description = "EC2 instance types for the general CPU workload node group"
  type        = list(string)
  default     = ["t3.small"]
}

variable "cpu_node_min_size" {
  description = "Minimum number of nodes in cpu-nodes"
  type        = number
  default     = 1
}

variable "cpu_node_max_size" {
  description = "Maximum number of nodes in cpu-nodes"
  type        = number
  default     = 2
}

variable "cpu_node_desired_size" {
  description = "Desired number of nodes in cpu-nodes"
  type        = number
  default     = 1
}

variable "gpu_node_instance_types" {
  description = "EC2 instance types for the gpu-nodes workload-isolation group (t3.small simulates GPU isolation under Free Plan limits)"
  type        = list(string)
  default     = ["t3.small"]
}

variable "gpu_node_min_size" {
  description = "Minimum number of nodes in gpu-nodes"
  type        = number
  default     = 1
}

variable "gpu_node_max_size" {
  description = "Maximum number of nodes in gpu-nodes"
  type        = number
  default     = 2
}

variable "gpu_node_desired_size" {
  description = "Desired number of nodes in gpu-nodes"
  type        = number
  default     = 1
}

variable "environment" {
  description = "Environment tag applied to EKS resources"
  type        = string
  default     = "dev"
}
