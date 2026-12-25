
output "vpc_id" {
  description = "The ID of the created VPC."
  value       = module.vpc.vpc_id
}

output "vpc_cidr_block" {
  description = "The IPv4 CIDR block assigned to the VPC."
  value       = module.vpc.vpc_cidr_block
}

output "public_subnet_ids" {
  description = "Public subnet IDs mapped by Availability Zone."
  value       = module.vpc.public_subnet_ids
}

output "private_subnet_ids" {
  description = "Private subnet IDs mapped by Availability Zone."
  value       = module.vpc.private_subnet_ids
}

output "isolated_subnet_ids" {
  description = "Isolated subnet IDs mapped by Availability Zone."
  value       = module.vpc.isolated_subnet_ids
}

output "nat_gateway_ids" {
  description = "The single shared NAT Gateway ID."
  value       = module.vpc.nat_gateway_ids
}

output "nat_gateway_public_ips" {
  description = "The public IP address of the shared NAT Gateway."
  value       = module.vpc.nat_gateway_public_ips
}
