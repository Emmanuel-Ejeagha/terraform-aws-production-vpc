# ---------------------------------------------------------------------------
# VPC outputs
# ---------------------------------------------------------------------------

output "vpc_id" {
  description = "The ID of the created VPC."
  value       = aws_vpc.this.id
}

output "vpc_cidr_block" {
  description = "The IPv4 CIDR block assigned to the VPC."
  value       = aws_vpc.this.cidr_block
}

output "vpc_arn" {
  description = "The ARN of the created VPC."
  value       = aws_vpc.this.arn
}

# ---------------------------------------------------------------------------
# Internet Gateway outputs
# ---------------------------------------------------------------------------

output "internet_gateway_id" {
  description = "The ID of the Internet Gateway, or null if no public subnets exist."
  value       = try(aws_internet_gateway.this[0].id, null)
}

# ---------------------------------------------------------------------------
# Subnet outputs
# ---------------------------------------------------------------------------

output "public_subnet_ids" {
  description = "Map of public subnet IDs keyed by Availability Zone."
  value = {
    for az, subnet in aws_subnet.public :
    az => subnet.id
  }
}

output "private_subnet_ids" {
  description = "Map of private subnet IDs keyed by Availability Zone."
  value = {
    for az, subnet in aws_subnet.private :
    az => subnet.id
  }
}

output "isolated_subnet_ids" {
  description = "Map of isolated subnet IDs keyed by Availability Zone."
  value = {
    for az, subnet in aws_subnet.isolated :
    az => subnet.id
  }
}

# ---------------------------------------------------------------------------
# Route table outputs
# ---------------------------------------------------------------------------

output "public_route_table_id" {
  description = "The public route table ID, or null if no public subnets exist."
  value       = try(aws_route_table.public[0].id, null)
}

output "private_route_table_ids" {
  description = "Map of private route table IDs keyed by Availability Zone."
  value = {
    for az, route_table in aws_route_table.private :
    az => route_table.id
  }
}

output "isolated_route_table_ids" {
  description = "Map of isolated route table IDs keyed by Availability Zone."
  value = {
    for az, route_table in aws_route_table.isolated :
    az => route_table.id
  }
}

# ---------------------------------------------------------------------------
# NAT Gateway outputs
# ---------------------------------------------------------------------------

output "nat_gateway_ids" {
  description = "Map of NAT Gateway IDs keyed by their Availability Zone."
  value = {
    for az, nat_gateway in aws_nat_gateway.this :
    az => nat_gateway.id
  }
}

output "nat_gateway_public_ips" {
  description = "Map of NAT Gateway Elastic IP addresses keyed by Availability Zone."
  value = {
    for az, eip in aws_eip.nat :
    az => eip.public_ip
  }
}

# ---------------------------------------------------------------------------
# Availability Zone outputs
# ---------------------------------------------------------------------------

output "availability_zones" {
  description = "The Availability Zones configured for this VPC."
  value       = var.availability_zones
}


output "flow_log_id" {
  description = "The VPC Flow Log ID, or null when Flow Logs are disabled."
  value       = try(aws_flow_log.this[0].id, null)
}

output "flow_log_group_name" {
  description = "The CloudWatch Log Group name for VPC Flow Logs, or null when disabled."
  value       = try(aws_cloudwatch_log_group.vpc_flow_logs[0].name, null)
}

output "flow_log_group_arn" {
  description = "The CloudWatch Log Group ARN for VPC Flow Logs, or null when disabled."
  value       = try(aws_cloudwatch_log_group.vpc_flow_logs[0].arn, null)
}
