output "cluster_name" {
  description = "Amazon EKS cluster name"
  value       = module.eks.cluster_name
}

output "cluster_arn" {
  description = "Amazon EKS cluster ARN"
  value       = module.eks.cluster_arn
}

output "cluster_endpoint" {
  description = "Endpoint for the EKS Kubernetes API server"
  value       = module.eks.cluster_endpoint
}

output "cluster_version" {
  description = "Kubernetes server version of the EKS cluster"
  value       = module.eks.cluster_version
}

output "vpc_id" {
  description = "VPC ID loaded from the VPC Terraform remote state"
  value       = data.terraform_remote_state.vpc.outputs.vpc_id
}

output "region" {
  description = "AWS region of the EKS cluster"
  value       = var.aws_region
}

output "configure_kubectl" {
  description = "Command to configure kubectl for this EKS cluster"
  value       = "aws eks --region ${var.aws_region} update-kubeconfig --name ${module.eks.cluster_name}"
}
