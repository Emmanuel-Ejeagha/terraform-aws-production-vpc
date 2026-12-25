
output "vpc_id" {
  description = "The ID of the created VPC."
  value       = module.vpc.vpc_id
}

output "flow_log_id" {
  description = "The VPC Flow Log ID."
  value       = module.vpc.flow_log_id
}

output "flow_log_group_name" {
  description = "The CloudWatch Log Group receiving VPC Flow Logs."
  value       = module.vpc.flow_log_group_name
}

output "flow_log_group_arn" {
  description = "The ARN of the CloudWatch Log Group."
  value       = module.vpc.flow_log_group_arn
}
