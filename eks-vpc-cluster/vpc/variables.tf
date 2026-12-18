variable "aws_region" {
  description = "AWS region for the VPC and EKS infrastructure"
  type        = string
  default     = "eu-north-1"
}

variable "aws_profile" {
  description = "Optional AWS CLI profile name (null uses default credentials or AWS_PROFILE env var)"
  type        = string
  default     = null
  nullable    = true
}

variable "vpc_name" {
  description = "Name prefix for the VPC and its networking resources"
  type        = string
  default     = "mlops-eks-vpc"
}

variable "vpc_cidr" {
  description = "IPv4 CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "azs" {
  description = "Availability zones used for public and private subnets"
  type        = list(string)
  default     = ["eu-north-1a", "eu-north-1b"]
}

variable "public_subnets" {
  description = "CIDR blocks for public subnets (one per availability zone)"
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.3.0/24"]
}

variable "private_subnets" {
  description = "CIDR blocks for private subnets (one per availability zone)"
  type        = list(string)
  default     = ["10.0.2.0/24", "10.0.4.0/24"]
}

variable "cluster_name" {
  description = "EKS cluster name used to tag subnets for Kubernetes load balancer discovery"
  type        = string
  default     = "goit-mlops-eks"
}

variable "enable_nat_gateway" {
  description = "Create a NAT gateway so worker nodes in private subnets have outbound internet access"
  type        = bool
  default     = true
}

variable "single_nat_gateway" {
  description = "Use a single shared NAT gateway across AZs to minimize lab/credit costs"
  type        = bool
  default     = true
}

variable "environment" {
  description = "Environment tag applied to VPC resources"
  type        = string
  default     = "dev"
}
