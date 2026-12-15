# TODO(storage): export the bucket name and the ECR repository URL.

output "backup_retention_days" {
  description = "Stub echo of backup retention until the bucket exists."
  value       = var.backup_retention_days
}
