variable "prefix" {
  description = "Resource name prefix and Project tag."
  type        = string
}

variable "vpc_id" {
  type = string
}

variable "public_subnet_ids" {
  type = list(string)
}

variable "app_subnet_ids" {
  description = "Private app subnet ids, one per AZ."
  type        = list(string)
}

variable "app_subnet_cidrs" {
  type = list(string)
}

variable "app_security_group_id" {
  description = "Security group for the k3s nodes."
  type        = string
}

variable "alb_security_group_id" {
  type = string
}

variable "instance_profile_name" {
  type = string
}

variable "ssm_parameter_names" {
  type = map(string)
}

variable "ecr_repository_url" {
  type = string
}

variable "deploy_bucket" {
  description = "Bucket holding the Kubernetes manifests under _deploy/k8s/."
  type        = string
}

variable "db_host" {
  description = "Private IP of the MySQL primary."
  type        = string
}

variable "app_name" {
  type    = string
  default = "qa-forum"
}

variable "aws_region" {
  type    = string
  default = "us-east-1"
}

variable "app_port" {
  description = "NodePort of the app Service (ALB target port)."
  type        = number
  default     = 30080
}

variable "hpa_cpu_target" {
  description = "HPA CPU target percent. Used by the manifest, echoed here."
  type        = number
}

variable "asg_cpu_target" {
  description = "Target tracking CPU percent for the agent ASG."
  type        = number
  default     = 60
}

variable "k3s_version" {
  type    = string
  default = "v1.31.4+k3s1"
}

variable "server_instance_type" {
  type    = string
  default = "t3.small"
}

variable "agent_instance_type" {
  type    = string
  default = "t3.small"
}

variable "agent_min" {
  type    = number
  default = 2
}

variable "agent_max" {
  type    = number
  default = 4
}

variable "peak_min" {
  description = "Agents during a scheduled peak window."
  type        = number
  default     = 3
}

variable "peak_windows" {
  description = "Scheduled peaks (UTC cron). 'scheduled-peaks' traffic pattern."
  type = map(object({
    start = string
    end   = string
  }))
  default = {
    morning = { start = "0 9 * * *", end = "0 12 * * *" }
    evening = { start = "0 18 * * *", end = "0 22 * * *" }
  }
}

variable "enable_alb" {
  description = "Create the ALB (costs money; keep off outside the demo window)."
  type        = bool
  default     = true
}
