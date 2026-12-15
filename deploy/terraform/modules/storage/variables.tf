variable "prefix" {
  description = "Resource name prefix and Project tag. Also the start of bucket and repository names."
  type        = string
}

variable "backup_retention_days" {
  description = "Lifecycle expiry in days for logical backups and noncurrent object versions."
  type        = number
}
