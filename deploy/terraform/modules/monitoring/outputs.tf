# TODO(monitoring): export alarm ARNs and the SNS topic ARN.

output "alert_cpu_pct" {
  description = "Stub echo of the CPU alarm threshold."
  value       = var.alert_cpu_pct
}

output "alert_5xx_per_min" {
  description = "Stub echo of the 5xx alarm threshold."
  value       = var.alert_5xx_per_min
}
