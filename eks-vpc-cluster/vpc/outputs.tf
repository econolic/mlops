output "vpc_id" {
  description = "VPC ID"
  value       = module.vpc.vpc_id
}

output "public_subnets" {
  description = "Public subnet IDs"
  value       = module.vpc.public_subnets
}

output "private_subnets" {
  description = "Private subnet IDs"
  value       = module.vpc.private_subnets
}

output "vpc_cidr_block" {
  description = "VPC IPv4 CIDR block"
  value       = module.vpc.vpc_cidr_block
}

output "azs" {
  description = "Availability zones configured in the VPC"
  value       = module.vpc.azs
}

output "nat_public_ips" {
  description = "Elastic IP addresses assigned to NAT gateways"
  value       = module.vpc.nat_public_ips
}
