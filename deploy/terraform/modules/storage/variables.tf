variable "prefix" {
  description = "Resource name prefix and Project tag. Also the start of the bucket name."
  type        = string
}

variable "backup_retention_days" {
  description = "Lifecycle expiry for logical backups."
  type        = number
}
