output "alerts_topic_arn" {
  description = "SNS topic that receives every alarm."
  value       = aws_sns_topic.alerts.arn
}

output "alarm_names" {
  description = "Alarms watching the server."
  value = [
    aws_cloudwatch_metric_alarm.system_recover.alarm_name,
    aws_cloudwatch_metric_alarm.instance_reboot.alarm_name,
    aws_cloudwatch_metric_alarm.cpu_high.alarm_name,
  ]
}
