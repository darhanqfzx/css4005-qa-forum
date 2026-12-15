output "vpc_id" {
  description = "VPC id."
  value       = module.network.vpc_id
}

output "public_subnet_ids" {
  description = "Public subnet ids, AZ a then AZ b."
  value       = module.network.public_subnet_ids
}

output "app_subnet_ids" {
  description = "App subnet ids, AZ a then AZ b."
  value       = module.network.app_subnet_ids
}

output "db_subnet_ids" {
  description = "Database subnet ids, AZ a then AZ b."
  value       = module.network.db_subnet_ids
}

output "alb_security_group_id" {
  description = "Load balancer security group. The only group open to the internet."
  value       = module.network.alb_security_group_id
}

output "app_security_group_id" {
  description = "k3s node security group. Inbound only from the load balancer."
  value       = module.network.app_security_group_id
}

output "db_security_group_id" {
  description = "MySQL security group. Inbound 3306 only from the app group and the peer."
  value       = module.network.db_security_group_id
}

output "nat_gateway_id" {
  description = "NAT gateway id, or null when enable_nat is false."
  value       = module.network.nat_gateway_id
}

output "files_bucket_name" {
  description = "Attachments S3 bucket name."
  value       = module.storage.files_bucket_name
}

output "files_bucket_arn" {
  description = "Attachments S3 bucket ARN."
  value       = module.storage.files_bucket_arn
}

output "backups_bucket_name" {
  description = "Database backups S3 bucket name."
  value       = module.storage.backups_bucket_name
}

output "backups_bucket_arn" {
  description = "Database backups S3 bucket ARN."
  value       = module.storage.backups_bucket_arn
}

output "ecr_repository_url" {
  description = "ECR repository URL for the app image."
  value       = module.storage.ecr_repository_url
}

output "ecr_repository_arn" {
  description = "ECR repository ARN for the app image."
  value       = module.storage.ecr_repository_arn
}
