# TODO(cluster): export the k3s server instance id, agent ASG name, and node role ARN.

output "hpa_cpu_target" {
  description = "Stub echo of the HPA target until the cluster module creates resources."
  value       = var.hpa_cpu_target
}
