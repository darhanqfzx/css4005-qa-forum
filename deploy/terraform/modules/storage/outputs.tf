output "files_bucket_name" {
  description = "Attachments S3 bucket name."
  value       = aws_s3_bucket.this["files"].bucket
}

output "files_bucket_arn" {
  description = "Attachments S3 bucket ARN."
  value       = aws_s3_bucket.this["files"].arn
}

output "backups_bucket_name" {
  description = "Database backups S3 bucket name."
  value       = aws_s3_bucket.this["backups"].bucket
}

output "backups_bucket_arn" {
  description = "Database backups S3 bucket ARN."
  value       = aws_s3_bucket.this["backups"].arn
}

output "ecr_repository_url" {
  description = "ECR repository URL for the app image."
  value       = aws_ecr_repository.app.repository_url
}

output "ecr_repository_arn" {
  description = "ECR repository ARN for the app image."
  value       = aws_ecr_repository.app.arn
}
