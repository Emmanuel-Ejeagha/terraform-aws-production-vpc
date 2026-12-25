
mock_provider "aws" {}

# ---------------------------------------------------------------------------
# Test 1: Valid subnet CIDRs inside the VPC
# ---------------------------------------------------------------------------

run "valid_subnet_cidrs" {
  command = plan

  variables {
    name               = "test-vpc"
    vpc_cidr           = "10.0.0.0/16"
    availability_zones = ["us-east-1a", "us-east-1b"]

    public_subnet_cidrs = [
      "10.0.1.0/24",
      "10.0.2.0/24"
    ]
  }

  assert {
    condition     = local.subnet_cidrs_within_vpc
    error_message = "Valid subnet CIDRs should be contained within the VPC."
  }

  assert {
    condition     = local.subnet_cidrs_do_not_overlap
    error_message = "Valid subnet CIDRs should not overlap."
  }
}

# ---------------------------------------------------------------------------
# Test 2: Reject a subnet outside the VPC CIDR
# ---------------------------------------------------------------------------

run "reject_subnet_outside_vpc" {
  command = plan

  variables {
    name               = "test-vpc"
    vpc_cidr           = "10.0.0.0/16"
    availability_zones = ["us-east-1a", "us-east-1b"]

    public_subnet_cidrs = [
      "10.0.1.0/24",
      "10.1.2.0/24"
    ]
  }

  expect_failures = [
    aws_vpc.this
  ]
}

# ---------------------------------------------------------------------------
# Test 3: Reject overlapping subnet CIDRs
# ---------------------------------------------------------------------------

run "reject_overlapping_subnets" {
  command = plan

  variables {
    name               = "test-vpc"
    vpc_cidr           = "10.0.0.0/16"
    availability_zones = ["us-east-1a", "us-east-1b"]

    public_subnet_cidrs = [
      "10.0.1.0/24",
      "10.0.2.0/24"
    ]

    private_subnet_cidrs = [
      "10.0.1.128/25",
      "10.0.3.0/24"
    ]
  }

  expect_failures = [
    aws_vpc.this
  ]
}

# ---------------------------------------------------------------------------
# Test 4: Reject subnet prefixes outside the supported range
# ---------------------------------------------------------------------------

run "reject_invalid_subnet_prefix" {
  command = plan

  variables {
    name               = "test-vpc"
    vpc_cidr           = "10.0.0.0/16"
    availability_zones = ["us-east-1a", "us-east-1b"]

    public_subnet_cidrs = [
      "10.0.1.0/24",
      "10.0.2.0/29"
    ]
  }

  expect_failures = [
    aws_vpc.this
  ]
}

# ---------------------------------------------------------------------------
# Test 5: Reject NAT Gateway without public subnets
# ---------------------------------------------------------------------------

run "reject_nat_without_public_subnets" {
  command = plan

  variables {
    name               = "test-vpc"
    vpc_cidr           = "10.0.0.0/16"
    availability_zones = ["us-east-1a", "us-east-1b"]

    private_subnet_cidrs = [
      "10.0.11.0/24",
      "10.0.12.0/24"
    ]

    enable_nat_gateway = true
  }

  expect_failures = [
    var.enable_nat_gateway
  ]
}

# Test 6: Single NAT Gateway deployment
run "single_nat_gateway_configuration" {
  command = plan

  variables {
    name                 = "single-nat-test"
    vpc_cidr             = "10.0.0.0/16"
    availability_zones   = ["us-east-1a", "us-east-1b"]
    public_subnet_cidrs  = ["10.0.1.0/24", "10.0.2.0/24"]
    private_subnet_cidrs = ["10.0.11.0/24", "10.0.12.0/24"]
    enable_nat_gateway   = true
    single_nat_gateway   = true
  }

  assert {
    condition     = length(local.nat_gateway_azs) == 1
    error_message = "Single NAT configuration must create one NAT Gateway."
  }

  assert {
    condition = alltrue([
      for az in var.availability_zones :
      local.private_subnet_nat_az[az] == var.availability_zones[0]
    ])
    error_message = "All private subnets must use the shared NAT Gateway AZ."
  }
}

# Test 7: One NAT Gateway per Availability Zone
run "multi_nat_gateway_configuration" {
  command = plan

  variables {
    name                 = "multi-nat-test"
    vpc_cidr             = "10.0.0.0/16"
    availability_zones   = ["us-east-1a", "us-east-1b"]
    public_subnet_cidrs  = ["10.0.1.0/24", "10.0.2.0/24"]
    private_subnet_cidrs = ["10.0.11.0/24", "10.0.12.0/24"]
    enable_nat_gateway   = true
    single_nat_gateway   = false
  }

  assert {
    condition     = length(local.nat_gateway_azs) == 2
    error_message = "Multi-AZ NAT configuration must create one NAT Gateway per AZ."
  }

  assert {
    condition = alltrue([
      for az in var.availability_zones :
      local.private_subnet_nat_az[az] == az
    ])
    error_message = "Each private subnet must use a NAT Gateway in its own AZ."
  }
}

# Test 8: NAT Gateway disabled
run "nat_gateway_disabled_configuration" {
  command = plan

  variables {
    name               = "no-nat-test"
    vpc_cidr           = "10.0.0.0/16"
    availability_zones = ["us-east-1a", "us-east-1b"]
  }

  assert {
    condition     = length(local.nat_gateway_azs) == 0
    error_message = "No NAT Gateway AZs should be configured when NAT is disabled."
  }

  assert {
    condition     = length(local.private_subnet_nat_az) == 0
    error_message = "Private subnet NAT mappings should be empty when NAT is disabled."
  }
}

# Test 9: Public, private and isolated subnet mapping
run "subnet_availability_zone_mapping" {
  command = plan

  variables {
    name                  = "subnet-mapping-test"
    vpc_cidr              = "10.0.0.0/16"
    availability_zones    = ["us-east-1a", "us-east-1b"]
    public_subnet_cidrs   = ["10.0.1.0/24", "10.0.2.0/24"]
    private_subnet_cidrs  = ["10.0.11.0/24", "10.0.12.0/24"]
    isolated_subnet_cidrs = ["10.0.21.0/24", "10.0.22.0/24"]
  }

  assert {
    condition = (
      toset(keys(local.public_subnets)) ==
      toset(var.availability_zones)
    )
    error_message = "Public subnets must map to every configured Availability Zone."
  }

  assert {
    condition = (
      toset(keys(local.private_subnets)) ==
      toset(var.availability_zones)
    )
    error_message = "Private subnets must map to every configured Availability Zone."
  }

  assert {
    condition = (
      toset(keys(local.isolated_subnets)) ==
      toset(var.availability_zones)
    )
    error_message = "Isolated subnets must map to every configured Availability Zone."
  }

  assert {
    condition = (
      local.public_subnets["us-east-1a"].cidr_block == "10.0.1.0/24" &&
      local.public_subnets["us-east-1b"].cidr_block == "10.0.2.0/24"
    )
    error_message = "Public subnet CIDRs must map to their corresponding AZs."
  }

  assert {
    condition = (
      local.private_subnets["us-east-1a"].cidr_block == "10.0.11.0/24" &&
      local.private_subnets["us-east-1b"].cidr_block == "10.0.12.0/24"
    )
    error_message = "Private subnet CIDRs must map to their corresponding AZs."
  }

  assert {
    condition = (
      local.isolated_subnets["us-east-1a"].cidr_block == "10.0.21.0/24" &&
      local.isolated_subnets["us-east-1b"].cidr_block == "10.0.22.0/24"
    )
    error_message = "Isolated subnet CIDRs must map to their corresponding AZs."
  }
}

# Test 10: Optional subnet groups can be omitted
run "optional_subnet_groups_disabled" {
  command = plan

  variables {
    name                = "optional-subnets-test"
    vpc_cidr            = "10.0.0.0/16"
    availability_zones  = ["us-east-1a", "us-east-1b"]
    public_subnet_cidrs = ["10.0.1.0/24", "10.0.2.0/24"]
  }

  assert {
    condition     = length(local.public_subnets) == 2
    error_message = "Two public subnets should be configured."
  }

  assert {
    condition     = length(local.private_subnets) == 0
    error_message = "Private subnets should be optional."
  }

  assert {
    condition     = length(local.isolated_subnets) == 0
    error_message = "Isolated subnets should be optional."
  }
}

# Test 11: Verify the module's exported output structure
run "module_output_contract" {
  command = plan

  variables {
    name                  = "output-contract-test"
    vpc_cidr              = "10.0.0.0/16"
    availability_zones    = ["us-east-1a", "us-east-1b"]
    public_subnet_cidrs   = ["10.0.1.0/24", "10.0.2.0/24"]
    private_subnet_cidrs  = ["10.0.11.0/24", "10.0.12.0/24"]
    isolated_subnet_cidrs = ["10.0.21.0/24", "10.0.22.0/24"]
    enable_nat_gateway    = true
    single_nat_gateway    = false
  }

  assert {
    condition     = output.vpc_cidr_block == "10.0.0.0/16"
    error_message = "The VPC CIDR output must match the configured VPC CIDR."
  }

  assert {
    condition     = length(output.public_subnet_ids) == 2
    error_message = "The public subnet output must contain two AZ mappings."
  }

  assert {
    condition     = length(output.private_subnet_ids) == 2
    error_message = "The private subnet output must contain two AZ mappings."
  }

  assert {
    condition     = length(output.isolated_subnet_ids) == 2
    error_message = "The isolated subnet output must contain two AZ mappings."
  }

  assert {
    condition     = length(output.nat_gateway_ids) == 2
    error_message = "The NAT Gateway output must contain two AZ mappings."
  }

  assert {
    condition     = length(output.nat_gateway_public_ips) == 2
    error_message = "The NAT Gateway public IP output must contain two AZ mappings."
  }

  assert {
    condition     = length(output.availability_zones) == 2
    error_message = "The Availability Zone output must contain both configured AZs."
  }

  assert {
    condition     = aws_default_security_group.this.tags["Name"] == "output-contract-test-default-security-group"
    error_message = "The module must manage and correctly tag the VPC default security group."
  }
}
# ---------------------------------------------------------------------------
# Test 12: VPC Flow Logs enabled
# ---------------------------------------------------------------------------

run "vpc_flow_logs_enabled" {
  command = plan

  variables {
    name                        = "flow-logs-test"
    vpc_cidr                    = "10.0.0.0/16"
    availability_zones          = ["us-east-1a", "us-east-1b"]
    enable_flow_logs            = true
    flow_logs_retention_in_days = 14
  }

  # Verify the IAM role.
  assert {
    condition = (
      length(aws_iam_role.vpc_flow_logs) == 1 &&
      aws_iam_role.vpc_flow_logs[0].name == "flow-logs-test-flow-logs"
    )
    error_message = "Exactly one correctly named Flow Logs IAM role must be created."
  }

  # Verify Flow Logs configuration.
  assert {
    condition     = aws_flow_log.this[0].traffic_type == "ALL"
    error_message = "VPC Flow Logs must capture all traffic."
  }

  assert {
    condition     = aws_flow_log.this[0].log_destination_type == "cloud-watch-logs"
    error_message = "VPC Flow Logs must deliver records to CloudWatch Logs."
  }

  assert {
    condition     = aws_flow_log.this[0].max_aggregation_interval == 600
    error_message = "VPC Flow Logs must use a 600-second aggregation interval."
  }

  # Verify CloudWatch retention.
  assert {
    condition     = aws_cloudwatch_log_group.vpc_flow_logs[0].retention_in_days == 14
    error_message = "The CloudWatch Log Group must use the configured 14-day retention."
  }

  # Verify the output.
  assert {
    condition     = output.flow_log_group_name == "/aws/vpc/flow-logs-test/flow-logs"
    error_message = "The Flow Logs CloudWatch Log Group name output must be correct."
  }

  # Verify the IAM trust policy.
  assert {
    condition = (
      jsondecode(aws_iam_role.vpc_flow_logs[0].assume_role_policy).Statement[0].Principal.Service
      == "vpc-flow-logs.amazonaws.com" &&
      jsondecode(aws_iam_role.vpc_flow_logs[0].assume_role_policy).Statement[0].Action
      == "sts:AssumeRole" &&
      jsondecode(aws_iam_role.vpc_flow_logs[0].assume_role_policy).Statement[0].Condition.StringEquals["aws:SourceAccount"]
      == data.aws_caller_identity.current.account_id &&
      jsondecode(aws_iam_role.vpc_flow_logs[0].assume_role_policy).Statement[0].Condition.ArnLike["aws:SourceArn"]
      == "arn:${data.aws_partition.current.partition}:ec2:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:vpc-flow-log/*"
    )
    error_message = "The Flow Logs IAM trust policy must restrict access to the VPC Flow Logs service, source account, and expected source ARN."
  }

  # Verify all five required CloudWatch Logs permissions.
  assert {
    condition = (
      contains(local.vpc_flow_logs_policy.Statement[0].Action, "logs:DescribeLogGroups") &&
      contains(local.vpc_flow_logs_policy.Statement[1].Action, "logs:CreateLogGroup") &&
      contains(local.vpc_flow_logs_policy.Statement[2].Action, "logs:CreateLogStream") &&
      contains(local.vpc_flow_logs_policy.Statement[2].Action, "logs:PutLogEvents") &&
      contains(local.vpc_flow_logs_policy.Statement[3].Action, "logs:DescribeLogStreams")
    )
    error_message = "The Flow Logs IAM policy must include all five required CloudWatch Logs permissions."
  }

  # Verify IAM permissions are scoped to the intended log group.
  assert {
    condition = (
      local.vpc_flow_logs_policy.Statement[0].Resource == "*" &&
      local.vpc_flow_logs_policy.Statement[1].Resource == local.flow_logs_log_group_arn &&
      local.vpc_flow_logs_policy.Statement[2].Resource == "${local.flow_logs_log_group_arn}:*" &&
      local.vpc_flow_logs_policy.Statement[3].Resource == local.flow_logs_log_group_arn
    )
    error_message = "The Flow Logs IAM policy must scope permissions to its CloudWatch Log Group wherever supported."
  }

  # Verify the log group naming convention.
  assert {
    condition = (
      local.flow_logs_log_group_name ==
      "/aws/vpc/flow-logs-test/flow-logs"
    )
    error_message = "The Flow Logs log group name must follow the expected naming convention."
  }
}

# ---------------------------------------------------------------------------
# Test 13: VPC Flow Logs disabled
# ---------------------------------------------------------------------------

run "vpc_flow_logs_disabled" {
  command = plan

  variables {
    name               = "flow-logs-disabled-test"
    vpc_cidr           = "10.0.0.0/16"
    availability_zones = ["us-east-1a", "us-east-1b"]

    enable_flow_logs = false
  }

  assert {
    condition     = length(aws_flow_log.this) == 0
    error_message = "No VPC Flow Log should be created when Flow Logs are disabled."
  }

  assert {
    condition     = length(aws_cloudwatch_log_group.vpc_flow_logs) == 0
    error_message = "No CloudWatch Log Group should be created when Flow Logs are disabled."
  }

  assert {
    condition     = length(aws_iam_role.vpc_flow_logs) == 0
    error_message = "No Flow Logs IAM role should be created when Flow Logs are disabled."
  }

  assert {
    condition     = length(aws_iam_role_policy.vpc_flow_logs) == 0
    error_message = "No Flow Logs IAM policy should be created when Flow Logs are disabled."
  }

  assert {
    condition     = output.flow_log_id == null
    error_message = "The Flow Log ID output should be null when Flow Logs are disabled."
  }

  assert {
    condition     = output.flow_log_group_name == null
    error_message = "The Flow Logs group name output should be null when Flow Logs are disabled."
  }

  assert {
    condition     = output.flow_log_group_arn == null
    error_message = "The Flow Logs group ARN output should be null when Flow Logs are disabled."
  }
}

# ---------------------------------------------------------------------------
# Test 14: Reject identical CIDRs across different subnet groups
# ---------------------------------------------------------------------------

run "reject_duplicate_subnet_cidrs" {
  command = plan

  variables {
    name               = "duplicate-cidr-test"
    vpc_cidr           = "10.0.0.0/16"
    availability_zones = ["us-east-1a", "us-east-1b"]

    public_subnet_cidrs = [
      "10.0.1.0/24",
      "10.0.2.0/24"
    ]

    private_subnet_cidrs = [
      "10.0.1.0/24",
      "10.0.12.0/24"
    ]
  }

  expect_failures = [
    aws_vpc.this
  ]
}

# ---------------------------------------------------------------------------
# Test 15: Reject non-canonical subnet CIDRs
# ---------------------------------------------------------------------------

run "reject_noncanonical_subnet_cidr" {
  command = plan

  variables {
    name               = "noncanonical-cidr-test"
    vpc_cidr           = "10.0.0.0/16"
    availability_zones = ["us-east-1a", "us-east-1b"]

    public_subnet_cidrs = [
      "10.0.1.25/24",
      "10.0.2.0/24"
    ]
  }

  expect_failures = [
    aws_vpc.this
  ]
}

run "reject_noncanonical_vpc_cidr" {
  command = plan

  variables {
    name               = "test-vpc"
    vpc_cidr           = "10.0.0.1/16"
    availability_zones = ["us-east-1a"]
  }

  expect_failures = [
    var.vpc_cidr
  ]
}

run "reject_whitespace_in_module_name" {
  command = plan

  variables {
    name               = " test-vpc "
    vpc_cidr           = "10.0.0.0/16"
    availability_zones = ["us-east-1a"]
  }

  expect_failures = [
    var.name
  ]
}