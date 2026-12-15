# TODO(database): export primary and replica instance ids and the EBS volume ids.
# Do not output passwords.

output "rpo_minutes" {
  description = "Stub echo of the recovery point objective."
  value       = var.rpo_minutes
}

output "rto_minutes" {
  description = "Stub echo of the recovery time objective."
  value       = var.rto_minutes
}
