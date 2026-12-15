output "files_bucket_name" {
  description = "Attachments S3 bucket name."
  value       = terraform_data.bucket["files"].input.name
}

output "files_bucket_arn" {
  description = "Attachments S3 bucket ARN."
  value       = "arn:aws:s3:::${terraform_data.bucket["files"].input.name}"
}

output "backups_bucket_name" {
  description = "Database backups S3 bucket name."
  value       = terraform_data.bucket["backups"].input.name
}

output "backups_bucket_arn" {
  description = "Database backups S3 bucket ARN."
  value       = "arn:aws:s3:::${terraform_data.bucket["backups"].input.name}"
}

output "ecr_repository_url" {
  description = "ECR repository URL for the app image."
  value       = aws_ecr_repository.app.repository_url
}

output "ecr_repository_arn" {
  description = "ECR repository ARN for the app image."
  value       = aws_ecr_repository.app.arn
}
