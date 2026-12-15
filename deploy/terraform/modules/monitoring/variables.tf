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
