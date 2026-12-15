variable "prefix" {
  description = "Resource name prefix (also the Project tag)."
  type        = string
}

variable "db_subnet_ids" {
  description = "Private DB subnet IDs; [0] = primary AZ, [1] = replica AZ."
  type        = list(string)
}

variable "db_subnet_cidrs" {
  description = "CIDRs of the DB subnets (same order as db_subnet_ids); used for fixed private IPs."
  type        = list(string)
}

variable "app_subnet_cidrs" {
  description = "App subnet CIDRs; MySQL users are bound to these networks only."
  type        = list(string)
}

variable "db_security_group_id" {
  type = string
}

variable "instance_profile_name" {
  description = "Existing instance profile (LabInstanceProfile) that lets the node read SSM and write S3."
  type        = string
}

variable "lab_role_arn" {
  description = "Existing role (LabRole) used by Data Lifecycle Manager."
  type        = string
}

variable "backups_bucket" {
  description = "S3 bucket for logical backups."
  type        = string
}

variable "ssm_parameter_names" {
  description = "Map of SSM parameter names (values are never passed to Terraform outputs)."
  type        = map(string)
}

variable "db_name" {
  type    = string
  default = "qa_forum"
}

variable "instance_type" {
  type    = string
  default = "t3.small"
}

variable "data_volume_gb" {
  type    = number
  default = 10
}

variable "backup_retention_days" {
  type = number
}

variable "backup_interval_min" {
  description = "Interval of logical backups. Must be < rpo_minutes to meet the RPO."
  type        = number
  default     = 10
}

variable "rpo_minutes" {
  type = number
}

variable "rto_minutes" {
  type = number
}

variable "password_min_length" {
  type = number
}

variable "password_require_symbol" {
  type = bool
}

variable "enable_replica" {
  type    = bool
  default = true
}

check "backup_interval_meets_rpo" {
  assert {
    condition     = var.backup_interval_min < var.rpo_minutes
    error_message = "backup_interval_min must be smaller than rpo_minutes."
  }
}

variable "enable_dlm" {
  description = "Create the DLM snapshot policy. Needs a role DLM can assume (LabRole may not allow it)."
  type        = bool
  default     = true
}
