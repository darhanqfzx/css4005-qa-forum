# TODO(monitoring): CloudWatch alarms for CPU above var.alert_cpu_pct and
# 5xx above var.alert_5xx_per_min, plus at least two of unhealthy targets,
# p95 latency, replication lag, and disk usage. SNS email. Stay inside the
# free-tier alarm and log quotas. Dashboard JSON can live next to this module.
