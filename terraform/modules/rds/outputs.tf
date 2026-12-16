output "database_endpoints" {
  value = { for k, v in aws_db_instance.rds : k => v.endpoint }
}

output "database_addresses" {
  description = "Hostname (sem porta) de cada instância"
  value       = { for k, v in aws_db_instance.rds : k => v.address }
}

output "database_arns" {
  value = { for k, v in aws_db_instance.rds : k => v.arn }
}