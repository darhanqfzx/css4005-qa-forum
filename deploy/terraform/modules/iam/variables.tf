variable "prefix" {
  description = "Resource name prefix and Project tag."
  type        = string
}

variable "password_min_length" {
  description = "Minimum password length enforced for generated database passwords."
  type        = number
  default     = 16

  validation {
    condition     = var.password_min_length >= 16 && var.password_min_length <= 128
    error_message = "password_min_length must be between 16 and 128."
  }
}
