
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

  name     = "basic-example-vpc"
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

  # Keep NAT disabled in this basic example
  # to avoid ongoing NAT Gateway charges.
  enable_nat_gateway = false

  enable_dns_support   = true
  enable_dns_hostnames = true

  map_public_ip_on_launch = false

  enable_flow_logs = false

  tags = {
    Environment = "example"
    Project     = "terraform-aws-production-vpc"
    ManagedBy   = "Terraform"
  }
}
