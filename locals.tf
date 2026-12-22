
locals {
  # ---------------------------------------------------------------------------
  # Resource naming and tagging
  # ---------------------------------------------------------------------------

  common_tags = merge(
    var.tags,
    {
      Name      = var.name
      ManagedBy = "Terraform"
      Module    = "terraform-aws-production-vpc"
    }
  )

  # ---------------------------------------------------------------------------
  # Availability Zone mapping
  # ---------------------------------------------------------------------------

  availability_zone_indices = {
    for index, az in var.availability_zones : az => index
  }

  # ---------------------------------------------------------------------------
  # Public subnet configuration
  # ---------------------------------------------------------------------------

  public_subnets = {
    for index, az in var.availability_zones : az => {
      cidr_block        = var.public_subnet_cidrs[index]
      availability_zone = az
    }
    if length(var.public_subnet_cidrs) > 0
  }

  # ---------------------------------------------------------------------------
  # Private subnet configuration
  # ---------------------------------------------------------------------------

  private_subnets = {
    for index, az in var.availability_zones : az => {
      cidr_block        = var.private_subnet_cidrs[index]
      availability_zone = az
    }
    if length(var.private_subnet_cidrs) > 0
  }

  # ---------------------------------------------------------------------------
  # Isolated subnet configuration
  # ---------------------------------------------------------------------------

  isolated_subnets = {
    for index, az in var.availability_zones : az => {
      cidr_block        = var.isolated_subnet_cidrs[index]
      availability_zone = az
    }
    if length(var.isolated_subnet_cidrs) > 0
  }

  # ---------------------------------------------------------------------------
  # NAT Gateway placement
  # ---------------------------------------------------------------------------

  nat_gateway_azs = var.enable_nat_gateway ? (
    var.single_nat_gateway
    ? [var.availability_zones[0]]
    : var.availability_zones
  ) : []

  # Maps each private subnet to the Availability Zone containing
  # the NAT Gateway it should use.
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

  subnet_cidrs_within_vpc = alltrue([
    for subnet_cidr in local.all_subnet_cidrs :
    can(cidrsubnet(var.vpc_cidr, 0, 0)) &&
    try(
      cidrcontains(
        var.vpc_cidr,
        cidrhost(subnet_cidr, 0)
      ) &&
      cidrcontains(
        var.vpc_cidr,
        cidrhost(
          subnet_cidr,
          pow(2, 32 - tonumber(split("/", subnet_cidr)[1])) - 1
        )
      ),
      false
    )
  ])

  subnet_cidrs_do_not_overlap = alltrue(flatten([
    for i, cidr_a in local.all_subnet_cidrs : [
      for j, cidr_b in local.all_subnet_cidrs :
      i >= j ? true : (
        !try(cidrcontains(cidr_a, cidrhost(cidr_b, 0)), false) &&
        !try(cidrcontains(cidr_b, cidrhost(cidr_a, 0)), false)
      )
    ]
  ]))
}
