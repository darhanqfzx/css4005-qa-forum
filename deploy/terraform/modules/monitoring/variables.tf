variable "prefix" {
  description = "Resource name prefix and Project tag."
  type        = string
}

variable "alert_cpu_pct" {
  description = "CPU utilization alarm threshold."
  type        = number
}

variable "alert_5xx_per_min" {
  description = "5xx count per minute that fires the alarm."
  type        = number
}

variable "agent_asg_name" {
  type = string
}

variable "enable_alb" {
  type = bool
}

variable "alb_arn_suffix" {
  type    = string
  default = null
}

variable "target_group_arn_suffix" {
  type    = string
  default = null
}

variable "alarm_email" {
  description = "E-mail for alarm notifications (needs a manual confirmation click). Empty = no subscription."
  type        = string
  default     = ""
}

variable "p95_latency_seconds" {
  type    = number
  default = 1
}

variable "replication_lag_seconds" {
  type    = number
  default = 60
}

variable "disk_used_pct" {
  type    = number
  default = 85
}

variable "log_retention_days" {
  description = "Short retention keeps CloudWatch Logs inside the free tier."
  type        = number
  default     = 7
}
