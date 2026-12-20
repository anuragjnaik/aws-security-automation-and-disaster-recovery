output "instance_id" {
  value = aws_instance.app.id
}

output "instance_arn" {
  value = aws_instance.app.arn
}

output "backup_vault_name" {
  value = aws_backup_vault.main.name
}

output "backup_role_arn" {
  value = aws_iam_role.backup.arn
}

output "sns_topic_arn" {
  value = aws_sns_topic.alerts.arn
}

output "logs_bucket" {
  value = aws_s3_bucket.logs.id
}

output "data_bucket" {
  value = aws_s3_bucket.data.id
}

output "lambda_name" {
  value = aws_lambda_function.checker.function_name
}
