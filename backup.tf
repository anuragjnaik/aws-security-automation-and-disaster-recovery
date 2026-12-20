# ---------- Task 6: AWS Backup (automated backups + retention) ----------

resource "aws_backup_vault" "main" {
  name          = "${local.name}-vault"
  force_destroy = true # lab only: lets destroy delete recovery points
}

resource "aws_backup_plan" "daily" {
  name = "${local.name}-daily-plan"

  rule {
    rule_name         = "daily-backup"
    target_vault_name = aws_backup_vault.main.name
    schedule          = var.backup_schedule

    lifecycle {
      delete_after = var.backup_retention_days # retention policy
    }
  }
}

# Back up everything tagged Backup=true (our EC2 instance has that tag)
resource "aws_backup_selection" "tagged" {
  name         = "${local.name}-tagged-resources"
  plan_id      = aws_backup_plan.daily.id
  iam_role_arn = aws_iam_role.backup.arn

  selection_tag {
    type  = "STRINGEQUALS"
    key   = "Backup"
    value = "true"
  }
}
