variable "prefix" {
  description = "Resource name prefix and Project tag."
  type        = string
}

variable "app_subnet_ids" {
  description = "Private app subnet ids, one per AZ."
  type        = list(string)
}

variable "app_security_group_id" {
  description = "Security group for the k3s nodes."
  type        = string
}

variable "hpa_cpu_target" {
  description = "HPA CPU target percent. Passed through for the later manifest."
  type        = number
}
