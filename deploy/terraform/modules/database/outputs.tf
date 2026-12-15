output "private_ips" {
  description = "Fixed private IPs of the MySQL nodes."
  value       = local.node_ip
}

output "primary_ip" {
  value = local.node_ip["primary"]
}

output "instance_ids" {
  value = { for k, i in aws_instance.mysql : k => i.id }
}

output "data_volume_ids" {
  value = { for k, v in aws_ebs_volume.data : k => v.id }
}

output "rpo_minutes" {
  value = var.rpo_minutes
}

output "rto_minutes" {
  value = var.rto_minutes
}
