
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

  name     = "multi-az-production-vpc"
  vpc_cidr = "10.10.0.0/16"

  availability_zones = [
    "us-east-1a",
    "us-east-1b"
  ]

  public_subnet_cidrs = [
    "10.10.1.0/24",
    "10.10.2.0/24"
  ]

  private_subnet_cidrs = [
    "10.10.11.0/24",
    "10.10.12.0/24"
  ]

  isolated_subnet_cidrs = [
    "10.10.21.0/24",
    "10.10.22.0/24"
  ]

  # Deploy one NAT Gateway per Availability Zone.
  enable_nat_gateway = true
  single_nat_gateway = false

  enable_dns_support   = true
  enable_dns_hostnames = true

  map_public_ip_on_launch = false

  # Disabled by default to avoid additional
  # CloudWatch Logs ingestion and storage costs.
  enable_flow_logs = false

  tags = {
    Environment = "production"
    Project     = "terraform-aws-production-vpc"
    ManagedBy   = "Terraform"
  }
}
