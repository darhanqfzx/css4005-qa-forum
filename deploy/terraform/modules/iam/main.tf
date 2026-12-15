# AWS Academy Learner Lab blocks creating IAM roles/profiles, so reuse the
# pre-provisioned LabRole and LabInstanceProfile.
data "aws_iam_role" "lab" {
  name = "LabRole"
}

data "aws_iam_instance_profile" "lab" {
  name = "LabInstanceProfile"
}

locals {
  db_password_length = max(24, var.password_min_length)

  secrets = {
    db_admin = {
      name   = "/${var.prefix}/db/admin_password"
      length = local.db_password_length
    }
    db_app_rw = {
      name   = "/${var.prefix}/db/app_rw_password"
      length = local.db_password_length
    }
    db_app_ro = {
      name   = "/${var.prefix}/db/app_ro_password"
      length = local.db_password_length
    }
    db_replication = {
      name   = "/${var.prefix}/db/replication_password"
      length = local.db_password_length
    }
    secret_key = {
      name   = "/${var.prefix}/app/secret_key"
      length = 48
    }
    k3s_token = {
      name   = "/${var.prefix}/k3s/token"
      length = 48
    }
  }
}

resource "random_password" "this" {
  for_each = local.secrets

  length      = each.value.length
  special     = false
  min_upper   = 1
  min_lower   = 1
  min_numeric = 1
}

resource "aws_ssm_parameter" "this" {
  for_each = local.secrets

  name  = each.value.name
  type  = "SecureString"
  value = random_password.this[each.key].result

  tags = {
    Name    = each.value.name
    Project = var.prefix
  }
}
