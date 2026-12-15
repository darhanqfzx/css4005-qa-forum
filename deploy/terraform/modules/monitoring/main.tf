# CloudWatch alarms, SNS notifications, log group and a dashboard.
# Alarm count is kept small (free tier: 10 alarms). Logs use 7-day retention.

locals {
  alb_dims = var.enable_alb ? { LoadBalancer = var.alb_arn_suffix } : {}
  tg_dims  = var.enable_alb ? { LoadBalancer = var.alb_arn_suffix, TargetGroup = var.target_group_arn_suffix } : {}
}

resource "aws_sns_topic" "alerts" {
  name = "${var.prefix}-alerts"

  tags = { Name = "${var.prefix}-alerts", Project = var.prefix }
}

resource "aws_sns_topic_subscription" "email" {
  count     = var.alarm_email == "" ? 0 : 1
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alarm_email
}

resource "aws_cloudwatch_log_group" "app" {
  name              = "/${var.prefix}/app"
  retention_in_days = var.log_retention_days

  tags = { Name = "${var.prefix}-app-logs", Project = var.prefix }
}

# 1. CPU of the k3s agents above alert_cpu_pct
resource "aws_cloudwatch_metric_alarm" "cpu" {
  alarm_name          = "${var.prefix}-cpu-high"
  alarm_description   = "Average CPU of the k3s agents is above ${var.alert_cpu_pct}%"
  namespace           = "AWS/EC2"
  metric_name         = "CPUUtilization"
  dimensions          = { AutoScalingGroupName = var.agent_asg_name }
  statistic           = "Average"
  period              = 300
  evaluation_periods  = 2
  threshold           = var.alert_cpu_pct
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]

  tags = { Project = var.prefix }
}

# 2. More than alert_5xx_per_min 5xx responses in one minute
resource "aws_cloudwatch_metric_alarm" "http_5xx" {
  count               = var.enable_alb ? 1 : 0
  alarm_name          = "${var.prefix}-5xx-high"
  alarm_description   = "More than ${var.alert_5xx_per_min} 5xx responses per minute"
  namespace           = "AWS/ApplicationELB"
  metric_name         = "HTTPCode_Target_5XX_Count"
  dimensions          = local.alb_dims
  statistic           = "Sum"
  period              = 60
  evaluation_periods  = 1
  threshold           = var.alert_5xx_per_min
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]

  tags = { Project = var.prefix }
}

# 3. Unhealthy targets
resource "aws_cloudwatch_metric_alarm" "unhealthy_targets" {
  count               = var.enable_alb ? 1 : 0
  alarm_name          = "${var.prefix}-unhealthy-targets"
  alarm_description   = "At least one target is failing ALB health checks"
  namespace           = "AWS/ApplicationELB"
  metric_name         = "UnHealthyHostCount"
  dimensions          = local.tg_dims
  statistic           = "Maximum"
  period              = 60
  evaluation_periods  = 2
  threshold           = 0
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]

  tags = { Project = var.prefix }
}

# 4. p95 latency
resource "aws_cloudwatch_metric_alarm" "latency_p95" {
  count               = var.enable_alb ? 1 : 0
  alarm_name          = "${var.prefix}-latency-p95"
  alarm_description   = "p95 target response time above ${var.p95_latency_seconds}s"
  namespace           = "AWS/ApplicationELB"
  metric_name         = "TargetResponseTime"
  dimensions          = local.alb_dims
  extended_statistic  = "p95"
  period              = 60
  evaluation_periods  = 3
  threshold           = var.p95_latency_seconds
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]

  tags = { Project = var.prefix }
}

# 5. MySQL replication lag (custom metric pushed by healthcheck.sh every minute)
resource "aws_cloudwatch_metric_alarm" "replication_lag" {
  alarm_name          = "${var.prefix}-replication-lag"
  alarm_description   = "MySQL replica is more than ${var.replication_lag_seconds}s behind (or stopped)"
  namespace           = "${var.prefix}/db"
  metric_name         = "ReplicationLagSeconds"
  dimensions          = { Role = "replica" }
  statistic           = "Maximum"
  period              = 60
  evaluation_periods  = 3
  threshold           = var.replication_lag_seconds
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "breaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]

  tags = { Project = var.prefix }
}

# 6. MySQL data disk usage on the primary
resource "aws_cloudwatch_metric_alarm" "db_disk" {
  alarm_name          = "${var.prefix}-db-disk"
  alarm_description   = "Primary data disk above ${var.disk_used_pct}%"
  namespace           = "${var.prefix}/db"
  metric_name         = "DiskUsedPercent"
  dimensions          = { Role = "primary" }
  statistic           = "Maximum"
  period              = 300
  evaluation_periods  = 1
  threshold           = var.disk_used_pct
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]

  tags = { Project = var.prefix }
}

resource "aws_cloudwatch_dashboard" "main" {
  dashboard_name = "${var.prefix}-overview"
  dashboard_body = jsonencode({
    widgets = concat([
      {
        type = "metric", x = 0, y = 0, width = 12, height = 6
        properties = {
          title       = "k3s agents CPU %"
          region      = "us-east-1"
          stat        = "Average"
          period      = 300
          metrics     = [["AWS/EC2", "CPUUtilization", "AutoScalingGroupName", var.agent_asg_name]]
          annotations = { horizontal = [{ label = "alarm", value = var.alert_cpu_pct }] }
        }
      },
      {
        type = "metric", x = 12, y = 0, width = 12, height = 6
        properties = {
          title  = "MySQL replication lag (s) and primary disk %"
          region = "us-east-1"
          stat   = "Maximum"
          period = 60
          metrics = [
            ["${var.prefix}/db", "ReplicationLagSeconds", "Role", "replica"],
            ["${var.prefix}/db", "DiskUsedPercent", "Role", "primary"],
          ]
        }
      },
      {
        type = "metric", x = 0, y = 6, width = 12, height = 6
        properties = {
          title   = "Agents in service"
          region  = "us-east-1"
          stat    = "Average"
          period  = 60
          metrics = [["AWS/AutoScaling", "GroupInServiceInstances", "AutoScalingGroupName", var.agent_asg_name]]
        }
      },
      ], var.enable_alb ? [
      {
        type = "metric", x = 12, y = 6, width = 12, height = 6
        properties = {
          title  = "Requests, 5xx and p95 latency"
          region = "us-east-1"
          period = 60
          metrics = [
            ["AWS/ApplicationELB", "RequestCount", "LoadBalancer", var.alb_arn_suffix, { stat = "Sum" }],
            ["AWS/ApplicationELB", "HTTPCode_Target_5XX_Count", "LoadBalancer", var.alb_arn_suffix, { stat = "Sum" }],
            ["AWS/ApplicationELB", "TargetResponseTime", "LoadBalancer", var.alb_arn_suffix, { stat = "p95", yAxis = "right" }],
          ]
        }
      },
    ] : [])
  })
}
