output "vpc_id" {
  value = aws_vpc.this.id
}

output "db_subnet_group_name" {
  value = aws_db_subnet_group.this.name
}

output "security_group_id" {
  value = aws_security_group.db.id
}

output "public_subnet_id" {
  description = "ID of the public subnet (null when enable_public = false)."
  value       = var.enable_public ? aws_subnet.public[0].id : null
}
