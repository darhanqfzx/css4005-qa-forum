output "instance_profile_name" {
  description = "Learner Lab instance profile name."
  value       = data.aws_iam_instance_profile.lab.name
}

output "role_arn" {
  description = "Learner Lab IAM role ARN."
  value       = data.aws_iam_role.lab.arn
}

output "ssm_parameter_names" {
  description = "SSM Parameter Store names for generated secrets (no values)."
  value       = { for k, p in aws_ssm_parameter.this : k => p.name }
}

output "ssm_parameter_arns" {
  description = "SSM Parameter Store ARNs for generated secrets (no values)."
  value       = { for k, p in aws_ssm_parameter.this : k => p.arn }
}
