# k3s on autoscaled VMs: 1 server (tainted, in AZ a) + agent ASG over both app subnets.
# The ALB sits in the public subnets and forwards to the NodePort on the agents.

data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

locals {
  server_ip = cidrhost(var.app_subnet_cidrs[0], 10)

  node_env = join("\n", [
    "SERVER_IP=${local.server_ip}",
    "K3S_VERSION=${var.k3s_version}",
    "PARAM_TOKEN=${var.ssm_parameter_names["k3s_token"]}",
    "PARAM_DB_RW=${var.ssm_parameter_names["db_app_rw"]}",
    "PARAM_SECRET_KEY=${var.ssm_parameter_names["secret_key"]}",
    "ECR_URL=${var.ecr_repository_url}",
    "DEPLOY_BUCKET=${var.deploy_bucket}",
    "DB_HOST=${var.db_host}",
    "APP_NAME=${var.app_name}",
    "LOG_GROUP=/${var.prefix}/app",
    "AWS_REGION=${var.aws_region}",
    "AWS_DEFAULT_REGION=${var.aws_region}",
  ])
}

resource "aws_instance" "server" {
  ami                    = data.aws_ssm_parameter.al2023.value
  instance_type          = var.server_instance_type
  subnet_id              = var.app_subnet_ids[0]
  private_ip             = local.server_ip
  vpc_security_group_ids = [var.app_security_group_id]
  iam_instance_profile   = var.instance_profile_name

  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  root_block_device {
    volume_size = 20
    volume_type = "gp3"
    encrypted   = true
  }

  user_data_replace_on_change = true
  user_data = templatefile("${path.module}/user_data.sh.tftpl", {
    node_env = local.node_env
    script   = base64gzip(file("${path.module}/../../../scripts/k3s/server.sh"))
  })

  tags = {
    Name    = "${var.prefix}-k3s-server"
    Project = var.prefix
    Role    = "k3s-server"
  }

  lifecycle {
    ignore_changes = [ami]
  }
}

resource "aws_launch_template" "agent" {
  name_prefix            = "${var.prefix}-k3s-agent-"
  image_id               = data.aws_ssm_parameter.al2023.value
  instance_type          = var.agent_instance_type
  vpc_security_group_ids = [var.app_security_group_id]

  iam_instance_profile {
    name = var.instance_profile_name
  }

  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  block_device_mappings {
    device_name = "/dev/xvda"
    ebs {
      volume_size = 20
      volume_type = "gp3"
      encrypted   = true
    }
  }

  user_data = base64encode(templatefile("${path.module}/user_data.sh.tftpl", {
    node_env = local.node_env
    script   = base64gzip(file("${path.module}/../../../scripts/k3s/agent.sh"))
  }))

  tag_specifications {
    resource_type = "instance"
    tags = {
      Name    = "${var.prefix}-k3s-agent"
      Project = var.prefix
      Role    = "k3s-agent"
    }
  }

  tags = {
    Name    = "${var.prefix}-k3s-agent-lt"
    Project = var.prefix
  }
}

resource "aws_autoscaling_group" "agents" {
  name                      = "${var.prefix}-k3s-agents"
  min_size                  = var.agent_min
  max_size                  = var.agent_max
  desired_capacity          = var.agent_min
  vpc_zone_identifier       = var.app_subnet_ids
  # EC2 checks only: the ALB health check includes /readyz, which fails whenever the database is down.
  # With ELB checks the ASG then terminated healthy nodes during a DB failover (drill of 2026-12-16).
  health_check_type         = "EC2"
  health_check_grace_period = 900
  target_group_arns         = var.enable_alb ? [aws_lb_target_group.app[0].arn] : []
  wait_for_capacity_timeout = "0"

  launch_template {
    id      = aws_launch_template.agent.id
    version = aws_launch_template.agent.latest_version
  }

  tag {
    key                 = "Project"
    value               = var.prefix
    propagate_at_launch = true
  }

  tag {
    key                 = "Name"
    value               = "${var.prefix}-k3s-agent"
    propagate_at_launch = true
  }

  depends_on = [aws_instance.server]

  lifecycle {
    ignore_changes = [desired_capacity]
  }
}

# Scheduled peaks: scale out before each window, back after it.
resource "aws_autoscaling_schedule" "peak_start" {
  for_each               = var.peak_windows
  scheduled_action_name  = "${var.prefix}-${each.key}-peak-start"
  autoscaling_group_name = aws_autoscaling_group.agents.name
  recurrence             = each.value.start
  min_size               = var.peak_min
  max_size               = var.agent_max
  desired_capacity       = var.peak_min
}

resource "aws_autoscaling_schedule" "peak_end" {
  for_each               = var.peak_windows
  scheduled_action_name  = "${var.prefix}-${each.key}-peak-end"
  autoscaling_group_name = aws_autoscaling_group.agents.name
  recurrence             = each.value.end
  min_size               = var.agent_min
  max_size               = var.agent_max
  desired_capacity       = var.agent_min
}

# Target tracking on top of the schedule for unexpected load.
resource "aws_autoscaling_policy" "cpu" {
  name                   = "${var.prefix}-cpu-target-tracking"
  autoscaling_group_name = aws_autoscaling_group.agents.name
  policy_type            = "TargetTrackingScaling"

  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }
    target_value = var.asg_cpu_target
  }
}

# Manifests for deploy.sh (image tag is substituted at deploy time).
resource "aws_s3_object" "manifests" {
  for_each     = fileset("${path.module}/../../../k8s", "*.yaml")
  bucket       = var.deploy_bucket
  key          = "_deploy/k8s/${each.value}"
  source       = "${path.module}/../../../k8s/${each.value}"
  etag         = filemd5("${path.module}/../../../k8s/${each.value}")
  content_type = "application/x-yaml"
}

# ---- ALB with self-signed HTTPS ----

resource "tls_private_key" "alb" {
  count     = var.enable_alb ? 1 : 0
  algorithm = "RSA"
  rsa_bits  = 2048
}

resource "tls_self_signed_cert" "alb" {
  count           = var.enable_alb ? 1 : 0
  private_key_pem = tls_private_key.alb[0].private_key_pem

  subject {
    common_name  = "${var.app_name}.${var.prefix}.example.com"
    organization = var.prefix
  }

  validity_period_hours = 24 * 14
  allowed_uses          = ["key_encipherment", "digital_signature", "server_auth"]
}

resource "aws_acm_certificate" "alb" {
  count            = var.enable_alb ? 1 : 0
  private_key      = tls_private_key.alb[0].private_key_pem
  certificate_body = tls_self_signed_cert.alb[0].cert_pem

  tags = {
    Name    = "${var.prefix}-selfsigned"
    Project = var.prefix
  }
}

resource "aws_lb" "app" {
  count              = var.enable_alb ? 1 : 0
  name               = "${var.prefix}-alb"
  load_balancer_type = "application"
  subnets            = var.public_subnet_ids
  security_groups    = [var.alb_security_group_id]

  tags = {
    Name    = "${var.prefix}-alb"
    Project = var.prefix
  }
}

resource "aws_lb_target_group" "app" {
  count    = var.enable_alb ? 1 : 0
  name     = "${var.prefix}-tg"
  port     = var.app_port
  protocol = "HTTP"
  vpc_id   = var.vpc_id

  deregistration_delay = 30

  health_check {
    path                = "/healthz"
    matcher             = "200"
    interval            = 15
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }

  tags = {
    Name    = "${var.prefix}-tg"
    Project = var.prefix
  }
}

resource "aws_lb_listener" "http" {
  count             = var.enable_alb ? 1 : 0
  load_balancer_arn = aws_lb.app[0].arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type = "redirect"
    redirect {
      port        = "443"
      protocol    = "HTTPS"
      status_code = "HTTP_301"
    }
  }
}

resource "aws_lb_listener" "https" {
  count             = var.enable_alb ? 1 : 0
  load_balancer_arn = aws_lb.app[0].arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06"
  certificate_arn   = aws_acm_certificate.alb[0].arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app[0].arn
  }
}
