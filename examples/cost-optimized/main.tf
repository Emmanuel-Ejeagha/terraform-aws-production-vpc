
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

  name     = "cost-optimized-vpc"
  vpc_cidr = "10.20.0.0/16"

  availability_zones = [
    "us-east-1a",
    "us-east-1b"
  ]

  public_subnet_cidrs = [
    "10.20.1.0/24",
    "10.20.2.0/24"
  ]

  private_subnet_cidrs = [
    "10.20.11.0/24",
    "10.20.12.0/24"
  ]

  isolated_subnet_cidrs = [
    "10.20.21.0/24",
    "10.20.22.0/24"
  ]

  # Use one shared NAT Gateway to reduce
  # hourly infrastructure costs.
  enable_nat_gateway = true
  single_nat_gateway = true

  enable_dns_support   = true
  enable_dns_hostnames = true

  map_public_ip_on_launch = false

  # Disabled to avoid additional CloudWatch costs.
  enable_flow_logs = false

  tags = {
    Environment = "development"
    Project     = "terraform-aws-production-vpc"
    ManagedBy   = "Terraform"
    CostProfile = "cost-optimized"
  }
}