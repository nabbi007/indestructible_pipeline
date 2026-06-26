output "db_identifier" {
  value = aws_db_instance.this.identifier
}

output "db_arn" {
  value = aws_db_instance.this.arn
}

output "db_endpoint" {
  value = aws_db_instance.this.address
}

output "password_ssm_parameter" {
  value = aws_ssm_parameter.db_password.name
}
