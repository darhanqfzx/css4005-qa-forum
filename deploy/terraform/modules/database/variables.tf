variable "prefix" {
  description = "Resource name prefix and Project tag."
  type        = string
}

variable "db_subnet_ids" {
  description = "Private database subnet ids, one per AZ."
  type        = list(string)
}

variable "db_security_group_id" {
  description = "Security group that allows MySQL only from the app tier."
  type        = string
}

variable "backup_retention_days" {
  description = "Snapshot and dump retention in days."
  type        = number
}

variable "rpo_minutes" {
  description = "Maximum acceptable data loss, in minutes."
  type        = number
}

variable "rto_minutes" {
  description = "Maximum acceptable restore and failover time, in minutes."
  type        = number
}

variable "password_min_length" {
  description = "MySQL validate_password.length."
  type        = number
}

variable "password_require_symbol" {
  description = "When false, validate_password.special_char_count is 0."
  type        = bool
}
