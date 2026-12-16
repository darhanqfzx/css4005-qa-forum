# Self-hosted MySQL 8.4: one primary + one asynchronous GTID replica in different AZs.
# No RDS, not in Kubernetes. Secrets are fetched from SSM by the node itself at boot.

data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

data "aws_subnet" "db" {
  count = length(var.db_subnet_ids)
  id    = var.db_subnet_ids[count.index]
}

locals {
  nodes = merge(
    { primary = 0 },
    var.enable_replica ? { replica = 1 } : {}
  )

  # fixed addresses: .10 in each DB subnet
  node_ip = { for role, idx in local.nodes : role => cidrhost(var.db_subnet_cidrs[idx], 10) }

  to_mysql_pattern = { for c in concat(var.app_subnet_cidrs) : c => "${join(".", slice(split(".", cidrhost(c, 0)), 0, 3))}.%" }
  app_hosts        = join(" ", values(local.to_mysql_pattern))
  db_hosts         = join(" ", [for c in var.db_subnet_cidrs : "${join(".", slice(split(".", cidrhost(c, 0)), 0, 3))}.%"])

  scripts = ["setup-mysql.sh", "backup.sh", "healthcheck.sh", "restore.sh", "promote.sh", "snapshot.sh"]
}

resource "aws_ebs_volume" "data" {
  for_each          = local.nodes
  availability_zone = data.aws_subnet.db[each.value].availability_zone
  size              = var.data_volume_gb
  type              = "gp3"
  encrypted         = true

  tags = {
    Name      = "${var.prefix}-mysql-${each.key}-data"
    Project   = var.prefix
    Backup    = "${var.prefix}-mysql"
    MysqlRole = each.key
  }
}

resource "aws_instance" "mysql" {
  for_each = local.nodes

  ami                    = data.aws_ssm_parameter.al2023.value
  instance_type          = var.instance_type
  subnet_id              = var.db_subnet_ids[each.value]
  private_ip             = local.node_ip[each.key]
  vpc_security_group_ids = [var.db_security_group_id]
  iam_instance_profile   = var.instance_profile_name
  monitoring             = false

  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    volume_size = 12
    volume_type = "gp3"
    encrypted   = true
  }

  user_data_replace_on_change = true
  user_data = templatefile("${path.module}/user_data.sh.tftpl", {
    node_env = join("\n", [
      "ROLE=${each.key}",
      "SERVER_ID=${each.key == "primary" ? 1 : 2}",
      "PREFIX=${var.prefix}",
      "DB_NAME=${var.db_name}",
      "VOLUME_ID=${aws_ebs_volume.data[each.key].id}",
      "BACKUP_BUCKET=${var.backups_bucket}",
      "PRIMARY_IP=${local.node_ip["primary"]}",
      "APP_HOSTS=\"${local.app_hosts}\"",
      "DB_HOSTS=\"${local.db_hosts}\"",
      "PW_MIN_LENGTH=${var.password_min_length}",
      "PW_REQUIRE_SYMBOL=${var.password_require_symbol}",
      "RPO_MINUTES=${var.rpo_minutes}",
      "RTO_MINUTES=${var.rto_minutes}",
      "BACKUP_INTERVAL_MIN=${var.backup_interval_min}",
      "SNAPSHOT_RETENTION_DAYS=${var.backup_retention_days}",
      "PARAM_ADMIN=${var.ssm_parameter_names["db_admin"]}",
      "PARAM_APP_RW=${var.ssm_parameter_names["db_app_rw"]}",
      "PARAM_APP_RO=${var.ssm_parameter_names["db_app_ro"]}",
      "PARAM_REPL=${var.ssm_parameter_names["db_replication"]}",
    ])
    scripts = { for f in local.scripts : f => base64gzip(file("${path.module}/../../../scripts/db/${f}")) }
  })

  tags = {
    Name      = "${var.prefix}-mysql-${each.key}"
    Project   = var.prefix
    MysqlRole = each.key
  }

  lifecycle {
    ignore_changes = [ami]
  }
}

resource "aws_volume_attachment" "data" {
  for_each    = local.nodes
  device_name = "/dev/sdf"
  volume_id   = aws_ebs_volume.data[each.key].id
  instance_id = aws_instance.mysql[each.key].id
}

# EBS snapshots of the data disks, retained for backup_retention_days. The default path is
# the snapshot.sh systemd timer on each DB node (DLM cannot be used with the Learner Lab
# LabRole). Optional DLM policy below stays off unless the role allows it. Snapshots alone
# cannot meet a 15-minute RPO; the 10-minute logical dumps in S3 do (see ADR on RPO).
resource "aws_dlm_lifecycle_policy" "mysql" {
  count              = var.enable_dlm ? 1 : 0
  description        = "${var.prefix} MySQL data disk snapshots"
  execution_role_arn = var.lab_role_arn
  state              = "ENABLED"

  policy_details {
    resource_types = ["VOLUME"]
    target_tags    = { Backup = "${var.prefix}-mysql" }

    schedule {
      name = "${var.prefix}-hourly"
      create_rule {
        interval      = 1
        interval_unit = "HOURS"
      }
      retain_rule {
        count = var.backup_retention_days * 24
      }
      tags_to_add = { Project = var.prefix }
      copy_tags   = true
    }
  }

  tags = { Name = "${var.prefix}-dlm", Project = var.prefix }
}
