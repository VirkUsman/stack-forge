output "address" {
  description = "Hostname of the instance."
  value       = aws_db_instance.this.address
}

output "port" {
  description = "Port the instance listens on."
  value       = aws_db_instance.this.port
}

output "db_name" {
  description = "Name of the initial database."
  value       = aws_db_instance.this.db_name
}

output "master_secret_arn" {
  description = "Secrets Manager ARN holding the generated master credentials."
  value       = aws_db_instance.this.master_user_secret[0].secret_arn
}

output "settings" {
  description = "The safety settings the instance was created with, exposed so environments can assert on them."
  value = {
    multi_az              = aws_db_instance.this.multi_az
    publicly_accessible   = aws_db_instance.this.publicly_accessible
    storage_encrypted     = aws_db_instance.this.storage_encrypted
    deletion_protection   = aws_db_instance.this.deletion_protection
    skip_final_snapshot   = aws_db_instance.this.skip_final_snapshot
    backup_retention_days = aws_db_instance.this.backup_retention_period
  }
}
