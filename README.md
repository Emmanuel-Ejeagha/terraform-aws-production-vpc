# Terraform AWS Production VPC

A reusable, configurable Terraform module for building structured AWS Virtual Private Clouds (VPCs) with public, private, and isolated subnets across multiple Availability Zones.

The module provides configurable networking foundations, including Internet Gateway connectivity, NAT Gateway strategies, route tables, DNS settings, and optional VPC Flow Logs delivered to Amazon CloudWatch Logs.

It is designed with security, modularity, maintainability, and cost awareness in mind.

> **Project status:** Core infrastructure configuration and automated validation tests are implemented. The module has not yet been independently verified through a complete deployment in a live AWS environment.

## Table of Contents

- [Features](#features)
- [Architecture](#architecture)
- [Requirements](#requirements)
- [Getting Started](#getting-started)
- [Usage](#usage)
- [Examples](#examples)
- [Subnet Design](#subnet-design)
- [NAT Gateway Strategies](#nat-gateway-strategies)
- [VPC Flow Logs](#vpc-flow-logs)
- [Input Variables](#input-variables)
- [Outputs](#outputs)
- [Validation and Testing](#validation-and-testing)
- [Security Considerations](#security-considerations)
- [Cost Considerations](#cost-considerations)
- [Limitations](#limitations)
- [Contributing](#contributing)
- [License](#license)

## Features

- **Custom VPC CIDR:** Configure the IPv4 address range for your network.
- **Multi-AZ networking:** Distribute subnets across multiple AWS Availability Zones.
- **Three subnet tiers:** Public, private, and isolated subnet groups.
- **Internet Gateway:** Provide internet connectivity for appropriately configured public subnets.
- **Configurable NAT Gateways:** Support a shared NAT Gateway or one NAT Gateway per Availability Zone.
- **Dedicated route tables:** Configure routing independently for each subnet tier.
- **DNS configuration:** Control VPC DNS support and DNS hostnames.
- **Optional VPC Flow Logs:** Capture all VPC traffic and deliver records to CloudWatch Logs.
- **IAM integration:** Create a dedicated IAM role and permissions policy for Flow Logs.
- **Default security group hardening:** Manage the VPC default security group and remove its default allow-all rules.
- **Resource tagging:** Apply consistent tags across module-managed resources.
- **Input validation:** Validate CIDR ranges, subnet overlap, subnet placement, and NAT configuration.
- **Automated tests:** Use Terraform's native testing framework and mocked AWS providers.

## Architecture

The module supports a network design with three subnet tiers.

```mermaid
flowchart TB
    Internet((Internet))
    IGW[Internet Gateway]
    VPC["AWS VPC"]

    subgraph Public["Public Subnets"]
        PUB1["Public Subnet - AZ A"]
        PUB2["Public Subnet - AZ B"]
        NAT1["NAT Gateway - AZ A"]
        NAT2["NAT Gateway - AZ B"]
    end

    subgraph Private["Private Subnets"]
        PRI1["Private Subnet - AZ A"]
        PRI2["Private Subnet - AZ B"]
    end

    subgraph Isolated["Isolated Subnets"]
        ISO1["Isolated Subnet - AZ A"]
        ISO2["Isolated Subnet - AZ B"]
    end

    Internet <--> IGW
    IGW <--> PUB1
    IGW <--> PUB2
    PUB1 --> NAT1
    PUB2 --> NAT2
    PRI1 --> NAT1
    PRI2 --> NAT2
    VPC --- PUB1
    VPC --- PUB2
    VPC --- PRI1
    VPC --- PRI2
    VPC --- ISO1
    VPC --- ISO2
```

The diagram illustrates the multi-AZ NAT configuration. Actual NAT placement depends on the selected configuration.

**Subnet behaviour:**

| Subnet type | Internet routing | Typical use |
|---|---|---|
| Public | Internet Gateway route | Internet-facing load balancers and appropriately configured public resources |
| Private | NAT Gateway route when enabled | Application servers and internal workloads |
| Isolated | No internet default route | Databases and workloads requiring network isolation |

All subnet types retain the VPC's local routing. A public subnet route alone does not make an EC2 instance internet-accessible; the instance also needs appropriate public IP addressing and security rules.

## Requirements

| Requirement | Version |
|---|---|
| Terraform | >= 1.9.0 |
| AWS Provider | >= 6.0, < 7.0 |
| AWS CLI | Recommended |
| AWS account | Required for deployment |

You also need AWS credentials configured with sufficient permissions to create the resources enabled by your configuration.

For VPC Flow Logs, the deploying identity needs the necessary IAM permissions, including permission to pass the Flow Logs IAM role.

## Getting Started

Clone the repository:

```bash
git clone <YOUR_GITHUB_REPOSITORY_URL>
cd terraform-aws-production-vpc
```

Initialize Terraform:

```bash
terraform init
```

Format the configuration:

```bash
terraform fmt -recursive
```

Validate the module:

```bash
terraform validate
```

Run the automated tests:

```bash
terraform test
```

## Usage

The following example assumes the module is located at the repository root and the consumer configuration is in `examples/basic/`.

Create `main.tf`:

```hcl
terraform {
  required_version = ">= 1.9.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0, < 7.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

module "vpc" {
  source = "../../"

  name     = "application-network"
  vpc_cidr = "10.0.0.0/16"

  availability_zones = [
    "us-east-1a",
    "us-east-1b"
  ]

  public_subnet_cidrs = [
    "10.0.1.0/24",
    "10.0.2.0/24"
  ]

  private_subnet_cidrs = [
    "10.0.11.0/24",
    "10.0.12.0/24"
  ]

  isolated_subnet_cidrs = [
    "10.0.21.0/24",
    "10.0.22.0/24"
  ]

  enable_nat_gateway = false

  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Environment = "development"
    Project     = "application-network"
    Owner       = "platform-team"
  }
}
```

This example creates the network without NAT Gateways to avoid their ongoing hourly and data-processing charges. Private subnets therefore have no internet egress through NAT.

Add outputs:

```hcl
output "vpc_id" {
  value = module.vpc.vpc_id
}

output "public_subnet_ids" {
  value = module.vpc.public_subnet_ids
}

output "private_subnet_ids" {
  value = module.vpc.private_subnet_ids
}

output "isolated_subnet_ids" {
  value = module.vpc.isolated_subnet_ids
}
```

Initialize and inspect the proposed changes:

```bash
terraform init
terraform fmt -recursive
terraform validate
terraform plan
```

Only deploy after reviewing the plan and understanding the associated AWS charges.

## Examples

The module includes four example configurations demonstrating different VPC deployment patterns and networking trade-offs.

### Basic Example

**Location:** `examples/basic/`

Demonstrates the fundamental VPC configuration with:

- Two Availability Zones.
- Public, private, and isolated subnets.
- Internet Gateway connectivity.
- NAT Gateway disabled to avoid ongoing NAT Gateway charges.
- VPC Flow Logs disabled.

This is a good starting point for understanding the module's core networking capabilities.

### Multi-AZ Example

**Location:** `examples/multi-az/`

Demonstrates a more resilient multi-AZ networking configuration with:

- Public, private, and isolated subnets across two Availability Zones.
- One NAT Gateway per Availability Zone.
- Private subnet routing through the NAT Gateway in the same AZ.
- Independent NAT Gateway infrastructure per AZ.

This configuration improves AZ-level network resilience but incurs higher NAT Gateway hourly and data-processing costs.

### Flow Logs Example

**Location:** `examples/flow-logs/`

Demonstrates optional VPC network monitoring with:

- VPC Flow Logs capturing all traffic.
- Dedicated IAM role and permissions.
- CloudWatch Logs integration.
- Configurable log retention (14 days in this example).
- NAT Gateway disabled to avoid additional infrastructure costs.

CloudWatch Logs ingestion and storage charges may apply.

### Cost-Optimized Example

**Location:** `examples/cost-optimized/`

Demonstrates a cost-conscious multi-AZ configuration using:

- Two Availability Zones.
- Public, private, and isolated subnets.
- One shared NAT Gateway in the first Availability Zone.
- Private subnet route tables in both AZs using the shared NAT Gateway.
- VPC Flow Logs disabled to avoid additional CloudWatch Logs costs.

**Important trade-off:** A single shared NAT Gateway reduces hourly NAT Gateway costs compared with deploying one per AZ. However, it introduces an Availability Zone dependency and may incur cross-AZ data-transfer charges.

This configuration is suitable for development, testing, and cost-sensitive environments where the reduced AZ-level resilience is an acceptable trade-off.

### Running an Example

Each example is a standalone Terraform root configuration that references the module in the repository root.

For example, to initialize and validate the cost-optimized configuration:

```bash
cd examples/cost-optimized
terraform init -backend=false
terraform validate
terraform plan
```

Review the plan before deploying. Running `terraform apply` creates billable AWS resources, including a NAT Gateway and an Elastic IP.

## Subnet Design

The module supports three subnet groups.

### Public Subnets

Public subnets are associated with a route table containing a default route to the Internet Gateway.

Typical workloads include:

- Internet-facing load balancers.
- Bastion hosts, when required.
- Public-facing infrastructure.

Resources still require appropriate public addressing and security configurations.

### Private Subnets

Private subnets do not receive a direct Internet Gateway default route.

When NAT Gateways are enabled, their route tables direct outbound internet traffic through the configured NAT Gateway.

Typical workloads include:

- Application servers.
- Internal APIs.
- Backend services.
- Container workloads.

### Isolated Subnets

Isolated subnets have no internet default route configured by this module.

Typical workloads include:

- Database servers.
- Internal data services.
- Workloads requiring restricted network connectivity.

The VPC local route remains available.

## NAT Gateway Strategies

The module supports two NAT Gateway configurations.

### Single NAT Gateway

```hcl
enable_nat_gateway = true
single_nat_gateway = true
```

Creates one NAT Gateway in the first configured Availability Zone and routes private subnet traffic through it.

**Advantages:**
- Lower NAT Gateway hourly costs.
- Simpler configuration.
- Useful for development and cost-sensitive environments.

**Trade-offs:**
- A single-AZ dependency.
- Potential cross-AZ data transfer charges.
- Reduced availability if the NAT Gateway's Availability Zone becomes unavailable.

### One NAT Gateway Per Availability Zone

```hcl
enable_nat_gateway = true
single_nat_gateway = false
```

Creates one NAT Gateway in each configured Availability Zone and routes each private subnet through the NAT Gateway in its own Availability Zone.

**Advantages:**
- Better Availability Zone isolation.
- Avoids routing private subnet internet traffic through another AZ's NAT Gateway.
- Reduces cross-AZ dependency.

**Trade-offs:**
- Higher hourly infrastructure costs.
- Each NAT Gateway also incurs data processing charges.

**Important:** NAT Gateway configuration requires one public subnet per configured Availability Zone, including when using a single shared NAT Gateway.

## VPC Flow Logs

VPC Flow Logs are optional and disabled by default.

Enable them:

```hcl
enable_flow_logs = true

flow_logs_retention_in_days = 14
```

When enabled, the module provisions:

- A CloudWatch Log Group.
- A dedicated IAM role.
- An IAM permissions policy.
- A VPC Flow Log capturing all traffic.
- Configurable CloudWatch retention.

The default retention period is 30 days.

Flow Logs help with:

- Network traffic analysis.
- Troubleshooting connectivity issues.
- Security monitoring.
- Investigating unexpected network activity.

CloudWatch Logs encrypts log data at rest by default using AWS-managed encryption. A customer-managed KMS key is not currently configurable through this module.

Enabling Flow Logs introduces CloudWatch Logs ingestion and storage costs. Review AWS pricing before enabling it in a long-running environment.

## Input Variables

| Variable | Type | Default | Description |
|---|---|---|---|
| `name` | string | Required | Name prefix for module-managed resources |
| `vpc_cidr` | string | Required | IPv4 CIDR block for the VPC |
| `availability_zones` | list(string) | Required | Availability Zones used by the module |
| `public_subnet_cidrs` | list(string) | `[]` | Public subnet CIDRs |
| `private_subnet_cidrs` | list(string) | `[]` | Private subnet CIDRs |
| `isolated_subnet_cidrs` | list(string) | `[]` | Isolated subnet CIDRs |
| `enable_nat_gateway` | bool | `false` | Whether to create NAT Gateways |
| `single_nat_gateway` | bool | `false` | Whether to use one shared NAT Gateway |
| `enable_dns_support` | bool | `true` | Enable VPC DNS resolution |
| `enable_dns_hostnames` | bool | `true` | Enable VPC DNS hostnames |
| `map_public_ip_on_launch` | bool | `false` | Automatically assign public IPv4 addresses to instances launched in public subnets |
| `enable_flow_logs` | bool | `false` | Enable VPC Flow Logs |
| `flow_logs_retention_in_days` | number | `30` | CloudWatch Log Group retention period |
| `tags` | map(string) | `{}` | Additional resource tags |

### Validation Rules

The module validates important configuration constraints, including:

- VPC CIDR must be a canonical IPv4 network address with a prefix between `/16` and `/28`.
- Subnet CIDRs must use canonical IPv4 network addresses.
- Subnet CIDRs must fall within the configured VPC range.
- Subnet CIDRs must not overlap.
- Subnet CIDRs must have prefixes between `/16` and `/28`.
- Each configured subnet group must contain either zero CIDRs or one CIDR per Availability Zone.
- Availability Zone entries must be unique and nonempty.
- NAT Gateways require public and private subnets.
- NAT Gateway configuration must be consistent with the selected strategy.

The module does not independently verify that the supplied Availability Zone names exist in the selected AWS region.

## Outputs

| Output | Description |
|---|---|
| `vpc_id` | Created VPC ID |
| `vpc_cidr_block` | VPC IPv4 CIDR |
| `vpc_arn` | VPC ARN |
| `internet_gateway_id` | Internet Gateway ID, or `null` |
| `public_subnet_ids` | Public subnet IDs mapped by AZ |
| `private_subnet_ids` | Private subnet IDs mapped by AZ |
| `isolated_subnet_ids` | Isolated subnet IDs mapped by AZ |
| `public_route_table_id` | Public route table ID, or `null` |
| `private_route_table_ids` | Private route table IDs mapped by AZ |
| `isolated_route_table_ids` | Isolated route table IDs mapped by AZ |
| `nat_gateway_ids` | NAT Gateway IDs mapped by AZ |
| `nat_gateway_public_ips` | NAT Gateway Elastic IP addresses mapped by AZ |
| `availability_zones` | Configured Availability Zones |
| `flow_log_id` | VPC Flow Log ID, or `null` |
| `flow_log_group_name` | Flow Logs CloudWatch Log Group name, or `null` |
| `flow_log_group_arn` | Flow Logs CloudWatch Log Group ARN, or `null` |

## Validation and Testing

The module uses Terraform's native testing framework.

Run:

```bash
terraform fmt -recursive
terraform validate
terraform test
```

Current automated test coverage includes:

- Valid subnet CIDR configurations.
- Subnets outside the VPC range.
- Overlapping subnet ranges.
- Invalid subnet prefixes.
- Duplicate and noncanonical CIDRs.
- NAT Gateway configuration validation.
- Availability Zone and subnet mapping.
- Optional subnet group behaviour.
- Output contract validation.
- VPC Flow Logs configuration.
- Flow Logs IAM trust policy and permissions.

### Continuous Integration

GitHub Actions automatically runs the following checks on pushes and pull requests targeting the `main` branch:

- Terraform formatting checks.
- Terraform initialization and validation.
- Terraform native automated tests.
- Initialization and validation of all four examples.
- TFLint analysis of the root module and all examples.
- Checkov infrastructure security scanning.

Checkov findings are reviewed and documented, including intentional skips for configurable CloudWatch retention and customer-managed KMS support.

**Latest local test result:**

```text
Success! 17 passed, 0 failed.
```

The current tests use a mocked AWS provider and plan-only test runs. They validate Terraform configuration and logic without creating actual AWS infrastructure.


## Security Considerations

- Use private or isolated subnets for internal workloads.
- Apply restrictive security group rules to application and database workloads.
- Avoid exposing administrative services directly to the internet.
- Use least-privilege IAM permissions.
- Protect Terraform state and avoid committing secrets.
- Review routing configurations before deployment.
- Enable Flow Logs when network visibility is required.
- Use appropriate encryption controls for workloads and downstream services.

### Default Security Group

The module manages the VPC's default security group and configures no ingress or egress rules.

When Terraform first applies this resource, it adopts the AWS-created default security group and removes its default allow-all rules.

This hardening does not create application-specific security groups. Consumers remain responsible for creating and attaching security groups with rules appropriate to their workloads.

**Deployment consideration:** If existing workloads rely on the VPC default security group's rules, review their dependencies before applying the module.

The module does not create database resources, application security groups, or custom network ACL configurations. These should be designed according to the consuming workload's security requirements.


## Cost Considerations

This module can create resources with ongoing AWS charges.

| Resource | Potential cost |
|---|---|
| VPC | No additional charge for the VPC itself |
| Subnets and route tables | No additional charge for the subnet or route table resources themselves |
| Internet Gateway | No hourly charge for an attached Internet Gateway |
| NAT Gateway | Hourly charge and data processing charge |
| Elastic IP | Charges may apply depending on usage and AWS pricing rules |
| VPC Flow Logs | CloudWatch Logs ingestion and storage charges |
| CloudWatch Log Group | Storage charges based on retained log data |

NAT Gateways can become a significant expense, particularly when deployed across several Availability Zones.

For learning, development, and cost-sensitive workloads, consider keeping NAT Gateways and Flow Logs disabled unless required.

Always consult the [AWS VPC pricing page](https://aws.amazon.com/vpc/pricing/) and [Amazon CloudWatch pricing](https://aws.amazon.com/cloudwatch/pricing/) before deployment.

## Limitations

The current module focuses on foundational VPC networking.

The following are not currently implemented as configurable module features:

- VPC endpoints.
- Custom network ACLs.
- Configurable customer-managed KMS encryption for the CloudWatch Logs group used by Flow Logs.
- IPv6 networking.
- Transit Gateway integration.
- VPC peering.
- VPN and Direct Connect connectivity.
- Application security groups.

These can be considered for future releases without compromising the module's core purpose.

## Contributing

Contributions, issues, suggestions, and improvements are welcome.

Before submitting changes:

1. Format the Terraform configuration.
2. Run Terraform validation.
3. Run the automated test suite.
4. Update documentation where necessary.
5. Explain any changes to resource behaviour or cost implications.

See [CONTRIBUTING.md](CONTRIBUTING.md) for contribution guidelines.

## License

See [LICENSE](LICENSE) for licensing information.
