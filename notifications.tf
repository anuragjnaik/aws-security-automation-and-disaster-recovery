# ---------- SNS + EventBridge: how alerts reach your email ----------

resource "aws_sns_topic" "alerts" {
  name = "${local.name}-security-alerts"
}

# >>> The email subscription. Value comes from terraform.tfvars (alert_email).
# After apply, AWS sends a confirmation email: you MUST click "Confirm subscription".
resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

# Allow EventBridge to publish to the topic
data "aws_iam_policy_document" "sns_from_events" {
  statement {
    sid       = "AllowEventBridgePublish"
    actions   = ["sns:Publish"]
    resources = [aws_sns_topic.alerts.arn]
    principals {
      type        = "Service"
      identifiers = ["events.amazonaws.com"]
    }
  }
}

resource "aws_sns_topic_policy" "alerts" {
  arn    = aws_sns_topic.alerts.arn
  policy = data.aws_iam_policy_document.sns_from_events.json
}

# Rule 1: High/Critical Security Hub findings -> email
resource "aws_cloudwatch_event_rule" "securityhub" {
  name        = "${local.name}-securityhub-high"
  description = "High and critical Security Hub findings"
  event_pattern = jsonencode({
    source        = ["aws.securityhub"]
    "detail-type" = ["Security Hub Findings - Imported"]
    detail = {
      findings = {
        Severity    = { Label = ["HIGH", "CRITICAL"] }
        RecordState = ["ACTIVE"]
        Workflow    = { Status = ["NEW"] }
      }
    }
  })
}

resource "aws_cloudwatch_event_target" "securityhub" {
  rule = aws_cloudwatch_event_rule.securityhub.name
  arn  = aws_sns_topic.alerts.arn

  input_transformer {
    input_paths = {
      sev      = "$.detail.findings[0].Severity.Label"
      title    = "$.detail.findings[0].Title"
      resource = "$.detail.findings[0].Resources[0].Id"
    }
    input_template = "\"Security Hub finding [<sev>]: <title> | resource: <resource>\""
  }
}

# Rule 2: GuardDuty findings with severity >= 7 -> email
resource "aws_cloudwatch_event_rule" "guardduty" {
  name        = "${local.name}-guardduty-high"
  description = "GuardDuty findings with severity 7 or higher"
  event_pattern = jsonencode({
    source        = ["aws.guardduty"]
    "detail-type" = ["GuardDuty Finding"]
    detail = {
      severity = [{ numeric = [">=", 7] }]
    }
  })
}

resource "aws_cloudwatch_event_target" "guardduty" {
  rule = aws_cloudwatch_event_rule.guardduty.name
  arn  = aws_sns_topic.alerts.arn

  input_transformer {
    input_paths = {
      sev   = "$.detail.severity"
      title = "$.detail.title"
    }
    input_template = "\"GuardDuty finding (severity <sev>): <title>\""
  }
}

# Rule 3: Any AWS Config rule turning NON_COMPLIANT -> email
resource "aws_cloudwatch_event_rule" "config_noncompliant" {
  name        = "${local.name}-config-noncompliant"
  description = "AWS Config rule became NON_COMPLIANT"
  event_pattern = jsonencode({
    source        = ["aws.config"]
    "detail-type" = ["Config Rules Compliance Change"]
    detail = {
      configRuleName      = [{ prefix = "${local.name}-" }]
      newEvaluationResult = { complianceType = ["NON_COMPLIANT"] }
    }
  })
}

resource "aws_cloudwatch_event_target" "config_noncompliant" {
  rule = aws_cloudwatch_event_rule.config_noncompliant.name
  arn  = aws_sns_topic.alerts.arn

  input_transformer {
    input_paths = {
      rule     = "$.detail.configRuleName"
      resource = "$.detail.resourceId"
    }
    input_template = "\"Config NON_COMPLIANT: rule <rule> failed for resource <resource>\""
  }
}

# Rule 4: Someone opens a security group -> run the Lambda immediately
resource "aws_cloudwatch_event_rule" "sg_change" {
  name        = "${local.name}-sg-change"
  description = "Security group ingress rule added"
  event_pattern = jsonencode({
    source        = ["aws.ec2"]
    "detail-type" = ["AWS API Call via CloudTrail"]
    detail = {
      eventName = ["AuthorizeSecurityGroupIngress"]
    }
  })
}

resource "aws_cloudwatch_event_target" "sg_change" {
  rule = aws_cloudwatch_event_rule.sg_change.name
  arn  = aws_lambda_function.checker.arn
}

resource "aws_lambda_permission" "sg_change" {
  statement_id  = "AllowEventBridgeSG"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.checker.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.sg_change.arn
}

# Rule 5: Scheduled scan (e.g. every hour)
resource "aws_cloudwatch_event_rule" "schedule" {
  name                = "${local.name}-checker-schedule"
  description         = "Run the misconfiguration checker on a schedule"
  schedule_expression = var.checker_schedule
}

resource "aws_cloudwatch_event_target" "schedule" {
  rule = aws_cloudwatch_event_rule.schedule.name
  arn  = aws_lambda_function.checker.arn
}

resource "aws_lambda_permission" "schedule" {
  statement_id  = "AllowEventBridgeSchedule"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.checker.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.schedule.arn
}