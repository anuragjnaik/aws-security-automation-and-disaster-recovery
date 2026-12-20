# No defaults except VPC values (same rule your mentor gave for Task 1).
# Real values live in terraform.tfvars.

variable "aws_region" {
  description = "AWS region to deploy into"
  type        = string
}

variable "project_name" {
  description = "Short lowercase project name, used in resource names"
  type        = string
}

variable "environment" {
  description = "Environment name, e.g. dev"
  type        = string
}

variable "alert_email" {
  description = "Email that receives all security alerts (SNS)"
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type for the protected demo server"
  type        = string
}

variable "backup_retention_days" {
  description = "Days AWS Backup keeps each recovery point"
  type        = number
}

variable "backup_schedule" {
  description = "Cron expression (UTC) for the daily backup"
  type        = string
}

variable "checker_schedule" {
  description = "How often the misconfiguration Lambda runs, e.g. rate(1 hour)"
  type        = string
}

# ---- VPC values: defaults allowed ----
variable "vpc_cidr" {
  description = "CIDR block of the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidr" {
  description = "CIDR block of the public subnet"
  type        = string
  default     = "10.0.1.0/24"
}
