output "sns_topic_arn" {
  value = aws_sns_topic.alerts.arn
}

output "log_group_name" {
  value = aws_cloudwatch_log_group.app.name
}

output "alarm_arns" {
  value = concat(
    [aws_cloudwatch_metric_alarm.cpu.arn, aws_cloudwatch_metric_alarm.replication_lag.arn, aws_cloudwatch_metric_alarm.db_disk.arn],
    aws_cloudwatch_metric_alarm.http_5xx[*].arn,
    aws_cloudwatch_metric_alarm.unhealthy_targets[*].arn,
    aws_cloudwatch_metric_alarm.latency_p95[*].arn,
  )
}

output "dashboard_name" {
  value = aws_cloudwatch_dashboard.main.dashboard_name
}
