# ---------------------------------------------------------------------------
# Resource naming, subnet mapping and NAT placement
# ---------------------------------------------------------------------------

locals {
  common_tags = merge(
    var.tags,
    {
      Name      = var.name
      ManagedBy = "Terraform"
      Module    = "terraform-aws-production-vpc"
    }
  )



  public_subnets = {
    for index, az in var.availability_zones : az => {
      cidr_block        = var.public_subnet_cidrs[index]
      availability_zone = az
    }
    if length(var.public_subnet_cidrs) > 0
  }

  private_subnets = {
    for index, az in var.availability_zones : az => {
      cidr_block        = var.private_subnet_cidrs[index]
      availability_zone = az
    }
    if length(var.private_subnet_cidrs) > 0
  }

  isolated_subnets = {
    for index, az in var.availability_zones : az => {
      cidr_block        = var.isolated_subnet_cidrs[index]
      availability_zone = az
    }
    if length(var.isolated_subnet_cidrs) > 0
  }

  nat_gateway_azs = var.enable_nat_gateway ? (
    var.single_nat_gateway
    ? [var.availability_zones[0]]
    : var.availability_zones
  ) : []

  private_subnet_nat_az = {
    for az in var.availability_zones : az => (
      var.single_nat_gateway
      ? var.availability_zones[0]
      : az
    )
    if var.enable_nat_gateway
  }
}

# ---------------------------------------------------------------------------
# Subnet CIDR validation
# ---------------------------------------------------------------------------

locals {
  all_subnet_cidrs = concat(
    var.public_subnet_cidrs,
    var.private_subnet_cidrs,
    var.isolated_subnet_cidrs
  )

  subnet_prefixes_valid = alltrue([
    for cidr in local.all_subnet_cidrs :
    try(
      tonumber(split("/", cidr)[1]) >= 16 &&
      tonumber(split("/", cidr)[1]) <= 28,
      false
    )
  ])

  # Ensure every subnet CIDR uses its canonical network address.
  subnet_cidrs_canonical = alltrue([
    for cidr in local.all_subnet_cidrs :
    try(cidrsubnet(cidr, 0, 0) == cidr, false)
  ])

  # Convert the first and last VPC addresses into numeric values.
  vpc_first_ip = try(
    sum([
      for index, octet in split(".", cidrhost(var.vpc_cidr, 0)) :
      tonumber(octet) * pow(256, 3 - index)
    ]),
    -1
  )

  vpc_last_ip = try(
    sum([
      for index, octet in split(".", cidrhost(var.vpc_cidr, -1)) :
      tonumber(octet) * pow(256, 3 - index)
    ]),
    -1
  )

  # Calculate each subnet's numeric address range.
  subnet_ranges = [
    for cidr in local.all_subnet_cidrs : {
      first = try(
        sum([
          for index, octet in split(".", cidrhost(cidr, 0)) :
          tonumber(octet) * pow(256, 3 - index)
        ]),
        -1
      )

      last = try(
        sum([
          for index, octet in split(".", cidrhost(cidr, -1)) :
          tonumber(octet) * pow(256, 3 - index)
        ]),
        -1
      )
    }
  ]

  subnet_cidrs_within_vpc = alltrue([
    for subnet in local.subnet_ranges :
    subnet.first >= 0 &&
    local.vpc_first_ip >= 0 &&
    subnet.first >= local.vpc_first_ip &&
    subnet.last <= local.vpc_last_ip
  ])

  subnet_cidrs_do_not_overlap = alltrue(flatten([
    for i, range_a in local.subnet_ranges : [
      for j, range_b in local.subnet_ranges :
      i >= j ? true : (
        range_a.first == -1 ||
        range_b.first == -1 ||
        range_a.last < range_b.first ||
        range_b.last < range_a.first
      )
    ]
  ]))
}

# ---------------------------------------------------------------------------
# VPC Flow Logs IAM policy
# ---------------------------------------------------------------------------

locals {
  flow_logs_log_group_name = "/aws/vpc/${var.name}/flow-logs"

  # Construct the log group ARN without referencing a conditional resource.
  # This keeps the local valid when Flow Logs are disabled.
  flow_logs_log_group_arn = "arn:${data.aws_partition.current.partition}:logs:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:log-group:${local.flow_logs_log_group_name}"

  vpc_flow_logs_policy = {
    Version = "2012-10-17"

    Statement = [
      {
        Effect   = "Allow"
        Action   = ["logs:DescribeLogGroups"]
        Resource = "*"
      },
      {
        Effect   = "Allow"
        Action   = ["logs:CreateLogGroup"]
        Resource = local.flow_logs_log_group_arn
      },
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "${local.flow_logs_log_group_arn}:*"
      },
      {
        Effect   = "Allow"
        Action   = ["logs:DescribeLogStreams"]
        Resource = local.flow_logs_log_group_arn
      }
    ]
  }
}