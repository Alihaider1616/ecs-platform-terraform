output "identifier" { value = aws_db_instance.this.identifier }

output "connection" {
  value = {
    host              = aws_db_instance.this.address
    name              = aws_db_instance.this.db_name
    secret_arn        = aws_db_instance.this.master_user_secret[0].secret_arn
    security_group_id = aws_security_group.this.id
  }
}
