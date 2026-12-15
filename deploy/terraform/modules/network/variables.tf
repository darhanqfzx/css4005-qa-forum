variable "prefix" {
  description = "Resource name prefix and Project tag."
  type        = string
}

variable "vpc_cidr" {
  description = "VPC CIDR."
  type        = string
}

variable "public_subnet_cidrs" {
  description = "Public subnet CIDRs, AZ a then AZ b."
  type        = list(string)
}

variable "app_subnet_cidrs" {
  description = "App subnet CIDRs, AZ a then AZ b."
  type        = list(string)
}

variable "db_subnet_cidrs" {
  description = "Database subnet CIDRs, AZ a then AZ b."
  type        = list(string)
}

variable "enable_nat" {
  description = "Create a single NAT gateway in public subnet a and route both app subnets through it."
  type        = bool
  default     = false
}

variable "app_port" {
  description = "NodePort the app service exposes on the k3s nodes. The load balancer forwards here."
  type        = number
  default     = 30080
}
