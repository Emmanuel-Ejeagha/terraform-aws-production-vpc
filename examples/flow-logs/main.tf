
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

  name     = "flow-logs-example"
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

  enable_nat_gateway = false

  enable_dns_support   = true
  enable_dns_hostnames = true

  # Enable VPC Flow Logs.
  enable_flow_logs = true

  # Retain network logs for 14 days.
  flow_logs_retention_in_days = 14

  tags = {
    Environment = "monitoring"
    Project     = "terraform-aws-production-vpc"
    ManagedBy   = "Terraform"
  }
}
