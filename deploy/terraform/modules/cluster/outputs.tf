output "hpa_cpu_target" {
  value = var.hpa_cpu_target
}

output "server_instance_id" {
  value = aws_instance.server.id
}

output "server_private_ip" {
  value = local.server_ip
}

output "agent_asg_name" {
  value = aws_autoscaling_group.agents.name
}

output "alb_dns_name" {
  description = "Public entry point (null when enable_alb = false)."
  value       = try(aws_lb.app[0].dns_name, null)
}

output "alb_arn_suffix" {
  value = try(aws_lb.app[0].arn_suffix, null)
}

output "target_group_arn_suffix" {
  value = try(aws_lb_target_group.app[0].arn_suffix, null)
}
