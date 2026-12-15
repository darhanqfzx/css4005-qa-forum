# TODO(database): MySQL 8.4 primary and replica on separate VMs, one per db subnet.
# Data directory on its own encrypted EBS volume. Async binlog replication.
# TODO(database): validate_password length = var.password_min_length and
# special_char_count = 0 when var.password_require_symbol is false.
# Roles admin, app_rw (DML only), app_ro (SELECT), and a replication user.
# TODO(database): logical dump at least every var.rpo_minutes, retained
# var.backup_retention_days. DLM snapshots are hourly at their shortest, so
# they do not meet a 15 minute RPO by themselves. Failover must finish within
# var.rto_minutes. Passwords come from SSM, never from tfvars.
