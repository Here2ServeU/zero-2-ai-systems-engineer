###############################################################################
# Module: guardrails (Stage 4)
# The safety nets a company puts around even a single server:
#   1. A budget that emails you before the bill grows.
#   2. Self-healing: AWS moves the server to healthy hardware if the hardware
#      fails, and reboots it if the operating system stops answering.
#   3. One alarm topic (SNS) that emails you when any of this happens.
###############################################################################

data "aws_region" "current" {}
data "aws_partition" "current" {}

# ----------------------------------------------------------------------------
# 3. Where alerts go. AWS sends a "Confirm subscription" email first:
#    click the link or you will get nothing.
# ----------------------------------------------------------------------------
resource "aws_sns_topic" "alerts" {
  name              = "${var.name}-alerts"
  kms_master_key_id = "alias/aws/sns"
}

resource "aws_sns_topic_subscription" "email" {
  count = var.alert_email == "" ? 0 : 1

  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

# ----------------------------------------------------------------------------
# 1. Budget for everything tagged with this chapter and environment.
# ----------------------------------------------------------------------------
resource "aws_budgets_budget" "monthly" {
  name         = "${var.name}-monthly"
  budget_type  = "COST"
  limit_amount = format("%.2f", var.monthly_budget_usd)
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  cost_filter {
    name   = "TagKeyValue"
    values = [format("user:Chapter$%s", var.chapter)]
  }

  dynamic "notification" {
    for_each = var.alert_email == "" ? [] : [
      { type = "ACTUAL", threshold = 80 },
      { type = "FORECASTED", threshold = 100 },
    ]
    content {
      comparison_operator        = "GREATER_THAN"
      threshold                  = notification.value.threshold
      threshold_type             = "PERCENTAGE"
      notification_type          = notification.value.type
      subscriber_email_addresses = [var.alert_email]
    }
  }
}

# ----------------------------------------------------------------------------
# 2. Self-healing alarms.
# ----------------------------------------------------------------------------

# Hardware problem on AWS's side -> recover onto new hardware (same IP, same disk).
resource "aws_cloudwatch_metric_alarm" "system_recover" {
  alarm_name          = "${var.name}-system-check-recover"
  alarm_description   = "AWS hardware failed under the server. Recovering it. Runbook: chapter-07-terraform/docs/runbook.md#system-check-failed"
  namespace           = "AWS/EC2"
  metric_name         = "StatusCheckFailed_System"
  statistic           = "Maximum"
  period              = 60
  evaluation_periods  = 2
  threshold           = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  dimensions = {
    InstanceId = var.instance_id
  }
  alarm_actions = [
    "arn:${data.aws_partition.current.partition}:automate:${data.aws_region.current.name}:ec2:recover",
    aws_sns_topic.alerts.arn,
  ]
}

# The operating system stopped answering -> reboot it.
resource "aws_cloudwatch_metric_alarm" "instance_reboot" {
  alarm_name          = "${var.name}-instance-check-reboot"
  alarm_description   = "The server's operating system stopped answering. Rebooting. Runbook: chapter-07-terraform/docs/runbook.md#instance-check-failed"
  namespace           = "AWS/EC2"
  metric_name         = "StatusCheckFailed_Instance"
  statistic           = "Maximum"
  period              = 60
  evaluation_periods  = 3
  threshold           = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  dimensions = {
    InstanceId = var.instance_id
  }
  alarm_actions = [
    "arn:${data.aws_partition.current.partition}:automate:${data.aws_region.current.name}:ec2:reboot",
    aws_sns_topic.alerts.arn,
  ]
}

# Busy for a long time -> tell a human (Chapter 08 adds automatic scaling).
resource "aws_cloudwatch_metric_alarm" "cpu_high" {
  alarm_name          = "${var.name}-cpu-high"
  alarm_description   = "CPU above ${var.cpu_alarm_percent}% for 15 minutes. Runbook: chapter-07-terraform/docs/runbook.md#cpu-high"
  namespace           = "AWS/EC2"
  metric_name         = "CPUUtilization"
  statistic           = "Average"
  period              = 300
  evaluation_periods  = 3
  threshold           = var.cpu_alarm_percent
  comparison_operator = "GreaterThanThreshold"
  dimensions = {
    InstanceId = var.instance_id
  }
  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]
}
