variable "aws_region" {
  description = "AWS region for every resource. One region only."
  type        = string
  default     = "us-east-1"
}

variable "prefix" {
  description = "Name prefix and Project tag. Personal variant resource_prefix."
  type        = string
  default     = "ci-darkhan-kunanbai-5372"

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{1,30}[a-z0-9]$", var.prefix))
    error_message = "prefix must be 3-32 characters: lowercase letters, digits, and hyphens."
  }
}

variable "vpc_cidr" {
  description = "VPC CIDR. Personal variant vpc_cidr. Subnets below must fit inside it."
  type        = string
  default     = "10.102.0.0/16"

  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0))
    error_message = "vpc_cidr must be a valid IPv4 CIDR."
  }
}

variable "public_subnet_cidrs" {
  description = "Public subnets (ALB, optional NAT), one per AZ: a then b."
  type        = list(string)
  default     = ["10.102.0.0/24", "10.102.1.0/24"]

  validation {
    condition     = length(var.public_subnet_cidrs) == 2 && alltrue([for c in var.public_subnet_cidrs : can(cidrhost(c, 0))])
    error_message = "public_subnet_cidrs needs exactly two valid CIDRs."
  }
}

variable "app_subnet_cidrs" {
  description = "Private app subnets (k3s), one per AZ: a then b."
  type        = list(string)
  default     = ["10.102.10.0/24", "10.102.11.0/24"]

  validation {
    condition     = length(var.app_subnet_cidrs) == 2 && alltrue([for c in var.app_subnet_cidrs : can(cidrhost(c, 0))])
    error_message = "app_subnet_cidrs needs exactly two valid CIDRs."
  }
}

variable "db_subnet_cidrs" {
  description = "Private database subnets (MySQL), one per AZ: a then b."
  type        = list(string)
  default     = ["10.102.20.0/24", "10.102.21.0/24"]

  validation {
    condition     = length(var.db_subnet_cidrs) == 2 && alltrue([for c in var.db_subnet_cidrs : can(cidrhost(c, 0))])
    error_message = "db_subnet_cidrs needs exactly two valid CIDRs."
  }
}

variable "enable_nat" {
  description = "Create one NAT gateway for the app subnets. Off by default: a NAT gateway is about $33/month and the budget is $15."
  type        = bool
  default     = false
}

variable "hpa_cpu_target" {
  description = "Kubernetes HPA CPU target percent. Personal variant hpa_cpu_target."
  type        = number
  default     = 60

  validation {
    condition     = var.hpa_cpu_target >= 1 && var.hpa_cpu_target <= 100
    error_message = "hpa_cpu_target must be between 1 and 100."
  }
}

variable "alert_cpu_pct" {
  description = "CPU alarm percent. Personal variant alert_cpu_pct. Keep the HPA target below this."
  type        = number
  default     = 70

  validation {
    condition     = var.alert_cpu_pct >= 1 && var.alert_cpu_pct <= 100
    error_message = "alert_cpu_pct must be between 1 and 100."
  }
}

variable "alert_5xx_per_min" {
  description = "Alarm when 5xx responses exceed this count per minute. Personal variant alert_5xx_per_min."
  type        = number
  default     = 20

  validation {
    condition     = var.alert_5xx_per_min >= 1
    error_message = "alert_5xx_per_min must be at least 1."
  }
}

variable "backup_retention_days" {
  description = "How long to keep EBS snapshots and logical dumps. Personal variant backup_retention_days."
  type        = number
  default     = 30

  validation {
    condition     = var.backup_retention_days >= 1
    error_message = "backup_retention_days must be at least 1."
  }
}

variable "rpo_minutes" {
  description = "Recovery point objective in minutes. Personal variant rpo. Backups must run at least this often."
  type        = number
  default     = 15

  validation {
    condition     = var.rpo_minutes >= 1
    error_message = "rpo_minutes must be at least 1."
  }
}

variable "rto_minutes" {
  description = "Recovery time objective in minutes. Personal variant rto. Restore and failover drills must finish within this."
  type        = number
  default     = 30

  validation {
    condition     = var.rto_minutes >= 1
    error_message = "rto_minutes must be at least 1."
  }
}

variable "password_min_length" {
  description = "Minimum password length for MySQL validate_password, the app checker, and CI. Personal variant."
  type        = number
  default     = 16

  validation {
    condition     = var.password_min_length >= 16 && var.password_min_length <= 128
    error_message = "password_min_length must be between 16 and 128."
  }
}

variable "password_require_symbol" {
  description = "Whether passwords must contain a symbol. Personal variant password_require_symbol."
  type        = bool
  default     = false
}

variable "enable_alb" {
  description = "Create the ALB. Keep false outside the demo window to save budget."
  type        = bool
  default     = true
}

variable "alarm_email" {
  description = "E-mail for alarm notifications. Set in the real terraform.tfvars, never commit it."
  type        = string
  default     = ""
}

variable "enable_dlm" {
  description = "Optional DLM snapshot policy. Off by default: the Learner Lab LabRole cannot be assumed by dlm.amazonaws.com, so snapshot.sh on the DB nodes does the job."
  type        = bool
  default     = false
}
