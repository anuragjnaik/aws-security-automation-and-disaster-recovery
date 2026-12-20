aws_region            = "ap-south-1"
project_name          = "sakha-secops"
environment           = "dev"
alert_email           = "naikanurag6003@gmail.com" 
instance_type         = "t3.micro"
backup_retention_days = 7
backup_schedule       = "cron(0 2 * * ? *)" # every day 02:00 UTC
checker_schedule      = "rate(1 hour)" # Lambda scan runs every hour
  