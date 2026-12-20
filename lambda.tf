# ---------- Task 7: Lambda that finds security misconfigurations ----------

# Terraform zips the Python file for us (no manual zip needed)
data "archive_file" "checker" {
  type        = "zip"
  source_file = "${path.module}/lambda/misconfig_checker.py"
  output_path = "${path.module}/lambda/misconfig_checker.zip"
}

resource "aws_cloudwatch_log_group" "checker" {
  name              = "/aws/lambda/${local.name}-misconfig-checker"
  retention_in_days = 14
}

resource "aws_lambda_function" "checker" {
  function_name    = "${local.name}-misconfig-checker"
  role             = aws_iam_role.lambda.arn
  runtime          = "python3.12"
  handler          = "misconfig_checker.lambda_handler" # <file name>.<function name>
  filename         = data.archive_file.checker.output_path
  source_code_hash = data.archive_file.checker.output_base64sha256
  timeout          = 60

  environment {
    variables = {
      SNS_TOPIC_ARN = aws_sns_topic.alerts.arn
    }
  }

  depends_on = [aws_cloudwatch_log_group.checker]
}
