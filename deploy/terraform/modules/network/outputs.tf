output "vpc_id" {
  description = "VPC id."
  value       = aws_vpc.this.id
}

output "public_subnet_ids" {
  description = "Public subnet ids, AZ a then AZ b."
  value       = [for key in local.zone_keys : aws_subnet.this["public-${key}"].id]
}

output "app_subnet_ids" {
  description = "App subnet ids, AZ a then AZ b."
  value       = [for key in local.zone_keys : aws_subnet.this["app-${key}"].id]
}

output "db_subnet_ids" {
  description = "Database subnet ids, AZ a then AZ b."
  value       = [for key in local.zone_keys : aws_subnet.this["db-${key}"].id]
}

output "alb_security_group_id" {
  description = "ALB security group id."
  value       = aws_security_group.alb.id
}

output "app_security_group_id" {
  description = "App security group id."
  value       = aws_security_group.app.id
}

output "db_security_group_id" {
  description = "Database security group id."
  value       = aws_security_group.db.id
}

output "nat_gateway_id" {
  description = "NAT gateway id, or null when disabled."
  value       = try(aws_nat_gateway.this[0].id, null)
}
