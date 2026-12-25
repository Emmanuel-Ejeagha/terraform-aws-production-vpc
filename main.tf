
# ---------------------------------------------------------------------------
# VPC
# ---------------------------------------------------------------------------

resource "aws_vpc" "this" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = var.enable_dns_support
  enable_dns_hostnames = var.enable_dns_hostnames

  tags = merge(
    local.common_tags,
    {
      Name = "${var.name}-vpc"
    }
  )

  lifecycle {
    precondition {
      condition     = length(var.availability_zones) >= 1
      error_message = "At least one Availability Zone must be specified."
    }

    precondition {
      condition     = local.subnet_cidrs_within_vpc
      error_message = "Every subnet CIDR must be contained within the VPC CIDR block."
    }

    precondition {
      condition     = local.subnet_cidrs_canonical
      error_message = "All subnet CIDRs must use canonical network addresses. For example, use 10.0.1.0/24 instead of 10.0.1.25/24."
    }

    precondition {
      condition     = local.subnet_prefixes_valid
      error_message = "Every subnet CIDR must use an IPv4 prefix between /16 and /28."
    }

    precondition {
      condition     = local.subnet_cidrs_do_not_overlap
      error_message = "Subnet CIDR blocks must not overlap across public, private, and isolated subnet groups."
    }
  }
}

# ---------------------------------------------------------------------------
# Default Security Group
# ---------------------------------------------------------------------------

resource "aws_default_security_group" "this" {
  vpc_id = aws_vpc.this.id

  # No ingress or egress rules are configured.
  # Terraform removes the default allow-all rules when it adopts this
  # security group.

  tags = merge(
    local.common_tags,
    {
      Name = "${var.name}-default-security-group"
    }
  )
}

# ---------------------------------------------------------------------------
# Internet Gateway
# ---------------------------------------------------------------------------

resource "aws_internet_gateway" "this" {
  count = length(local.public_subnets) > 0 ? 1 : 0

  vpc_id = aws_vpc.this.id

  tags = merge(
    local.common_tags,
    {
      Name = "${var.name}-igw"
    }
  )
}

# ---------------------------------------------------------------------------
# Public Subnets
# ---------------------------------------------------------------------------

resource "aws_subnet" "public" {
  for_each = local.public_subnets

  vpc_id                  = aws_vpc.this.id
  cidr_block              = each.value.cidr_block
  availability_zone       = each.value.availability_zone
  map_public_ip_on_launch = var.map_public_ip_on_launch

  tags = merge(
    local.common_tags,
    {
      Name = "${var.name}-public-${each.key}"
      Tier = "public"
    }
  )
}

# ---------------------------------------------------------------------------
# Private Subnets
# ---------------------------------------------------------------------------

resource "aws_subnet" "private" {
  for_each = local.private_subnets

  vpc_id                  = aws_vpc.this.id
  cidr_block              = each.value.cidr_block
  availability_zone       = each.value.availability_zone
  map_public_ip_on_launch = false

  tags = merge(
    local.common_tags,
    {
      Name = "${var.name}-private-${each.key}"
      Tier = "private"
    }
  )
}

# ---------------------------------------------------------------------------
# Isolated Subnets
# ---------------------------------------------------------------------------

resource "aws_subnet" "isolated" {
  for_each = local.isolated_subnets

  vpc_id                  = aws_vpc.this.id
  cidr_block              = each.value.cidr_block
  availability_zone       = each.value.availability_zone
  map_public_ip_on_launch = false

  tags = merge(
    local.common_tags,
    {
      Name = "${var.name}-isolated-${each.key}"
      Tier = "isolated"
    }
  )
}

# ---------------------------------------------------------------------------
# Public Route Table
# ---------------------------------------------------------------------------

resource "aws_route_table" "public" {
  count = length(local.public_subnets) > 0 ? 1 : 0

  vpc_id = aws_vpc.this.id

  tags = merge(
    local.common_tags,
    {
      Name = "${var.name}-public-rt"
      Tier = "public"
    }
  )
}

resource "aws_route" "public_internet_gateway" {
  count = length(local.public_subnets) > 0 ? 1 : 0

  route_table_id         = aws_route_table.public[0].id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.this[0].id
}

resource "aws_route_table_association" "public" {
  for_each = aws_subnet.public

  subnet_id      = each.value.id
  route_table_id = aws_route_table.public[0].id
}

# ---------------------------------------------------------------------------
# Private Route Tables
# ---------------------------------------------------------------------------

resource "aws_route_table" "private" {
  for_each = local.private_subnets

  vpc_id = aws_vpc.this.id

  tags = merge(
    local.common_tags,
    {
      Name = "${var.name}-private-${each.key}-rt"
      Tier = "private"
    }
  )
}

resource "aws_route_table_association" "private" {
  for_each = aws_subnet.private

  subnet_id      = each.value.id
  route_table_id = aws_route_table.private[each.key].id
}

# ---------------------------------------------------------------------------
# Isolated Route Tables
# ---------------------------------------------------------------------------

resource "aws_route_table" "isolated" {
  for_each = local.isolated_subnets

  vpc_id = aws_vpc.this.id

  tags = merge(
    local.common_tags,
    {
      Name = "${var.name}-isolated-${each.key}-rt"
      Tier = "isolated"
    }
  )
}

resource "aws_route_table_association" "isolated" {
  for_each = aws_subnet.isolated

  subnet_id      = each.value.id
  route_table_id = aws_route_table.isolated[each.key].id
}

# ---------------------------------------------------------------------------
# NAT Gateway Elastic IP Addresses
# ---------------------------------------------------------------------------

resource "aws_eip" "nat" {
  for_each = toset(local.nat_gateway_azs)

  domain = "vpc"

  tags = merge(
    local.common_tags,
    {
      Name = "${var.name}-nat-eip-${each.key}"
    }
  )
}

# ---------------------------------------------------------------------------
# NAT Gateways
# ---------------------------------------------------------------------------

resource "aws_nat_gateway" "this" {
  for_each = toset(local.nat_gateway_azs)

  allocation_id = aws_eip.nat[each.key].id
  subnet_id     = aws_subnet.public[each.key].id

  connectivity_type = "public"

  tags = merge(
    local.common_tags,
    {
      Name = "${var.name}-nat-${each.key}"
    }
  )

  depends_on = [
    aws_internet_gateway.this
  ]
}

# ---------------------------------------------------------------------------
# Private Subnet Routes Through NAT Gateways
# ---------------------------------------------------------------------------

resource "aws_route" "private_nat_gateway" {
  for_each = local.private_subnet_nat_az

  route_table_id         = aws_route_table.private[each.key].id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.this[each.value].id
}

# ---------------------------------------------------------------------------
# VPC Flow Logs - CloudWatch Logs
# ---------------------------------------------------------------------------

resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  count = var.enable_flow_logs ? 1 : 0

  # Retention is configurable. The example uses 14 days to control costs.
  # Consumers can select 365 days or longer where required.
  #checkov:skip=CKV_AWS_338:Retention is configurable; the example uses 14 days for cost-conscious logging.

  # CloudWatch Logs encrypts data at rest by default using AWS-managed encryption.
  # Customer-managed KMS key support is not currently exposed by this module.
  #checkov:skip=CKV_AWS_158:AWS-managed encryption is enabled by default; customer-managed KMS support is not currently exposed.

  name              = "/aws/vpc/${var.name}/flow-logs"
  retention_in_days = var.flow_logs_retention_in_days

  tags = local.common_tags
}

# ---------------------------------------------------------------------------
# VPC Flow Logs IAM Role
# ---------------------------------------------------------------------------

resource "aws_iam_role" "vpc_flow_logs" {
  count = var.enable_flow_logs ? 1 : 0

  name = "${var.name}-flow-logs"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"

    Statement = [{
      Effect = "Allow"

      Principal = {
        Service = "vpc-flow-logs.amazonaws.com"
      }

      Action = "sts:AssumeRole"

      Condition = {
        StringEquals = {
          "aws:SourceAccount" = data.aws_caller_identity.current.account_id
        }

        ArnLike = {
          "aws:SourceArn" = "arn:${data.aws_partition.current.partition}:ec2:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:vpc-flow-log/*"
        }
      }
    }]
  })

  tags = local.common_tags
}

# ---------------------------------------------------------------------------
# VPC Flow Logs IAM Policy
# ---------------------------------------------------------------------------

resource "aws_iam_role_policy" "vpc_flow_logs" {
  count = var.enable_flow_logs ? 1 : 0

  name = "${var.name}-vpc-flow-logs-policy"
  role = aws_iam_role.vpc_flow_logs[0].id

  policy = jsonencode(local.vpc_flow_logs_policy)
}

# ---------------------------------------------------------------------------
# VPC Flow Logs
# ---------------------------------------------------------------------------

resource "aws_flow_log" "this" {
  count = var.enable_flow_logs ? 1 : 0

  vpc_id               = aws_vpc.this.id
  traffic_type         = "ALL"
  log_destination_type = "cloud-watch-logs"

  log_destination = aws_cloudwatch_log_group.vpc_flow_logs[0].arn
  iam_role_arn    = aws_iam_role.vpc_flow_logs[0].arn

  max_aggregation_interval = 600

  depends_on = [
    aws_iam_role_policy.vpc_flow_logs
  ]

  tags = local.common_tags
}
