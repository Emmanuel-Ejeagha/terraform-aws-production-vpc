
variable "name" {
  description = "Name used to identify the VPC and its associated resources."
  type        = string

  validation {
    condition     = length(trimspace(var.name)) >= 3 && length(var.name) <= 50
    error_message = "The VPC name must contain between 3 and 50 characters."
  }
}

variable "vpc_cidr" {
  description = "IPv4 CIDR block for the VPC. AWS supports VPC IPv4 CIDRs between /16 and /28."
  type        = string

  validation {
    condition = (
      can(cidrnetmask(var.vpc_cidr)) &&
      try(
        tonumber(split("/", var.vpc_cidr)[1]) >= 16 &&
        tonumber(split("/", var.vpc_cidr)[1]) <= 28,
        false
      )
    )
    error_message = "The VPC CIDR must be a valid IPv4 CIDR with a prefix between /16 and /28."
  }
}

variable "availability_zones" {
  description = "AWS Availability Zones in which to deploy the VPC subnets."
  type        = list(string)

  validation {
    condition = (
      length(var.availability_zones) >= 1 &&
      length(var.availability_zones) <= 6 &&
      length(distinct(var.availability_zones)) == length(var.availability_zones) &&
      alltrue([
        for az in var.availability_zones : length(trimspace(az)) > 0
      ])
    )
    error_message = "Specify between 1 and 6 unique, non-empty Availability Zones."
  }
}

variable "public_subnet_cidrs" {
  description = "List of IPv4 CIDR blocks for public subnets. Supply one CIDR per Availability Zone, or an empty list to disable public subnets."
  type        = list(string)
  default     = []

  validation {
    condition = (
      length(var.public_subnet_cidrs) == 0 ||
      length(var.public_subnet_cidrs) == length(var.availability_zones)
    )
    error_message = "Provide either no public subnets or exactly one public subnet CIDR per Availability Zone."
  }

  validation {
    condition = alltrue([
      for cidr in var.public_subnet_cidrs : can(cidrnetmask(cidr))
    ])
    error_message = "All public subnet CIDRs must be valid IPv4 CIDR blocks."
  }

  validation {
    condition = (
      length(distinct(var.public_subnet_cidrs)) ==
      length(var.public_subnet_cidrs)
    )
    error_message = "Public subnet CIDRs must be unique."
  }
}

variable "private_subnet_cidrs" {
  description = "List of IPv4 CIDR blocks for private subnets. Supply one CIDR per Availability Zone, or an empty list to disable private subnets."
  type        = list(string)
  default     = []

  validation {
    condition = (
      length(var.private_subnet_cidrs) == 0 ||
      length(var.private_subnet_cidrs) == length(var.availability_zones)
    )
    error_message = "Provide either no private subnets or exactly one private subnet CIDR per Availability Zone."
  }

  validation {
    condition = alltrue([
      for cidr in var.private_subnet_cidrs : can(cidrnetmask(cidr))
    ])
    error_message = "All private subnet CIDRs must be valid IPv4 CIDR blocks."
  }

  validation {
    condition = (
      length(distinct(var.private_subnet_cidrs)) ==
      length(var.private_subnet_cidrs)
    )
    error_message = "Private subnet CIDRs must be unique."
  }
}

variable "isolated_subnet_cidrs" {
  description = "List of IPv4 CIDR blocks for isolated subnets without internet routing. Supply one CIDR per Availability Zone, or an empty list to disable them."
  type        = list(string)
  default     = []

  validation {
    condition = (
      length(var.isolated_subnet_cidrs) == 0 ||
      length(var.isolated_subnet_cidrs) == length(var.availability_zones)
    )
    error_message = "Provide either no isolated subnets or exactly one isolated subnet CIDR per Availability Zone."
  }

  validation {
    condition = alltrue([
      for cidr in var.isolated_subnet_cidrs : can(cidrnetmask(cidr))
    ])
    error_message = "All isolated subnet CIDRs must be valid IPv4 CIDR blocks."
  }

  validation {
    condition = (
      length(distinct(var.isolated_subnet_cidrs)) ==
      length(var.isolated_subnet_cidrs)
    )
    error_message = "Isolated subnet CIDRs must be unique."
  }
}



variable "enable_nat_gateway" {
  description = "Whether to create NAT Gateway resources for private subnet internet access."
  type        = bool
  default     = false

  validation {
    condition = (
      !var.enable_nat_gateway ||
      (
        length(var.private_subnet_cidrs) > 0 &&
        length(var.public_subnet_cidrs) > 0
      )
    )
    error_message = "NAT Gateways require at least one private subnet and at least one public subnet."
  }
}


variable "single_nat_gateway" {
  description = "Whether to deploy a single shared NAT Gateway instead of one NAT Gateway per Availability Zone."
  type        = bool
  default     = false

  validation {
    condition = (
      !var.single_nat_gateway ||
      var.enable_nat_gateway
    )
    error_message = "single_nat_gateway can only be true when enable_nat_gateway is true."
  }
}

variable "enable_dns_support" {
  description = "Whether DNS resolution is enabled within the VPC."
  type        = bool
  default     = true
}

variable "enable_dns_hostnames" {
  description = "Whether DNS hostnames are enabled for instances with public IP addresses."
  type        = bool
  default     = true
}

variable "map_public_ip_on_launch" {
  description = "Whether instances launched in public subnets automatically receive public IPv4 addresses."
  type        = bool
  default     = false
}


variable "enable_flow_logs" {
  description = "Whether to enable VPC Flow Logs for network traffic monitoring."
  type        = bool
  default     = false
}

variable "flow_logs_retention_in_days" {
  description = "Number of days to retain VPC Flow Logs in CloudWatch Logs."
  type        = number
  default     = 30

  validation {
    condition = contains([
      1, 3, 5, 7, 14, 30, 60, 90, 120, 150,
      180, 365, 400, 545, 731, 1096, 1827,
      2192, 2557, 2922, 3288, 3653
    ], var.flow_logs_retention_in_days)

    error_message = "Specify a supported CloudWatch Logs retention period."
  }
}

variable "tags" {
  description = "A map of additional tags to apply to supported resources."
  type        = map(string)
  default     = {}
}


validation {
  condition = (
    !var.enable_nat_gateway ||
    length(var.public_subnet_cidrs) == length(var.availability_zones)
  )
  error_message = "When NAT Gateways are enabled, provide one public subnet per Availability Zone."
}
