data "aws_availability_zones" "available" {
  state = "available"

  filter {
    name   = "opt-in-status"
    values = ["opt-in-not-required"]
  }
}

locals {
  zone_keys = ["a", "b"]
  azs       = slice(data.aws_availability_zones.available.names, 0, 2)

  subnet_cidrs = {
    public = var.public_subnet_cidrs
    app    = var.app_subnet_cidrs
    db     = var.db_subnet_cidrs
  }

  subnets = merge([
    for tier, cidrs in local.subnet_cidrs : {
      for idx, cidr in cidrs : "${tier}-${local.zone_keys[idx]}" => {
        tier = tier
        cidr = cidr
        az   = local.azs[idx]
      }
    }
  ]...)
}

resource "aws_vpc" "this" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name    = "${var.prefix}-vpc"
    Project = var.prefix
  }

  lifecycle {
    precondition {
      condition     = length(data.aws_availability_zones.available.names) >= 2
      error_message = "The selected region needs at least two availability zones."
    }
  }
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name    = "${var.prefix}-igw"
    Project = var.prefix
  }
}

resource "aws_subnet" "this" {
  for_each = local.subnets

  vpc_id                  = aws_vpc.this.id
  cidr_block              = each.value.cidr
  availability_zone       = each.value.az
  map_public_ip_on_launch = each.value.tier == "public"

  tags = {
    Name    = "${var.prefix}-${each.key}"
    Project = var.prefix
    Tier    = each.value.tier
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.this.id
  }

  tags = {
    Name    = "${var.prefix}-public-rt"
    Project = var.prefix
  }
}

resource "aws_route_table" "app" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name    = "${var.prefix}-app-rt"
    Project = var.prefix
  }
}

resource "aws_route_table" "db" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name    = "${var.prefix}-db-rt"
    Project = var.prefix
  }
}

resource "aws_route_table_association" "public" {
  for_each = toset(local.zone_keys)

  subnet_id      = aws_subnet.this["public-${each.key}"].id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "app" {
  for_each = toset(local.zone_keys)

  subnet_id      = aws_subnet.this["app-${each.key}"].id
  route_table_id = aws_route_table.app.id
}

resource "aws_route_table_association" "db" {
  for_each = toset(local.zone_keys)

  subnet_id      = aws_subnet.this["db-${each.key}"].id
  route_table_id = aws_route_table.db.id
}

# One NAT for app (and db, when enabled for SSM/S3) subnets, only when enable_nat is true.
resource "aws_eip" "nat" {
  count = var.enable_nat ? 1 : 0

  domain = "vpc"

  tags = {
    Name    = "${var.prefix}-nat-eip"
    Project = var.prefix
  }

  depends_on = [aws_internet_gateway.this]
}

resource "aws_nat_gateway" "this" {
  count = var.enable_nat ? 1 : 0

  allocation_id = aws_eip.nat[0].id
  subnet_id     = aws_subnet.this["public-a"].id

  tags = {
    Name    = "${var.prefix}-nat"
    Project = var.prefix
  }
}

resource "aws_route" "app_nat" {
  count = var.enable_nat ? 1 : 0

  route_table_id         = aws_route_table.app.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.this[0].id
}

resource "aws_route" "db_nat" {
  count = var.enable_nat ? 1 : 0

  route_table_id         = aws_route_table.db.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.this[0].id
}

# Lock down the VPC default security group with no rules.
resource "aws_default_security_group" "this" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name    = "${var.prefix}-default-sg"
    Project = var.prefix
  }
}

resource "aws_security_group" "alb" {
  name        = "${var.prefix}-alb-sg"
  description = "Internet entry. Inbound 80 and 443 only. Forwards to the app security group."
  vpc_id      = aws_vpc.this.id

  ingress {
    description = "HTTP from the internet"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTPS from the internet"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description     = "App port on the k3s nodes"
    from_port       = var.app_port
    to_port         = var.app_port
    protocol        = "tcp"
    security_groups = [aws_security_group.app.id]
  }

  tags = {
    Name    = "${var.prefix}-alb-sg"
    Project = var.prefix
  }
}

resource "aws_security_group" "app" {
  name        = "${var.prefix}-app-sg"
  description = "k3s nodes. Inbound from the load balancer and from other nodes. Egress to MySQL and HTTPS."
  vpc_id      = aws_vpc.this.id

  # Inline egress replaces the AWS default allow-all. Ingress from the ALB is a
  # separate rule so this group and the ALB group do not form a dependency cycle.
  # HTTP (80) is required for apt over HTTP on Ubuntu nodes.
  egress {
    description = "HTTP for apt package repositories"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "HTTPS for ECR, SSM, and S3 until VPC endpoints exist"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description     = "MySQL on the database security group"
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_security_group.db.id]
  }

  egress {
    description = "k3s API, kubelet, and VXLAN between nodes"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    self        = true
  }

  tags = {
    Name    = "${var.prefix}-app-sg"
    Project = var.prefix
  }
}

resource "aws_vpc_security_group_ingress_rule" "app_from_alb" {
  security_group_id            = aws_security_group.app.id
  referenced_security_group_id = aws_security_group.alb.id
  ip_protocol                  = "tcp"
  from_port                    = var.app_port
  to_port                      = var.app_port
  description                  = "App port from the load balancer"

  tags = {
    Name    = "${var.prefix}-app-from-alb"
    Project = var.prefix
  }
}

resource "aws_vpc_security_group_ingress_rule" "app_from_self" {
  security_group_id            = aws_security_group.app.id
  referenced_security_group_id = aws_security_group.app.id
  ip_protocol                  = "-1"
  description                  = "k3s node to node"

  tags = {
    Name    = "${var.prefix}-app-from-self"
    Project = var.prefix
  }
}

resource "aws_security_group" "db" {
  name        = "${var.prefix}-db-sg"
  description = "MySQL primary and replica. Inbound 3306 from the app group and the peer only."
  vpc_id      = aws_vpc.this.id

  egress {
    description = "MySQL replication to the peer"
    from_port   = 3306
    to_port     = 3306
    protocol    = "tcp"
    self        = true
  }

  dynamic "egress" {
    for_each = var.enable_nat ? [1] : []

    content {
      description = "HTTPS via NAT for SSM and S3 backups"
      from_port   = 443
      to_port     = 443
      protocol    = "tcp"
      cidr_blocks = ["0.0.0.0/0"]
    }
  }

  tags = {
    Name    = "${var.prefix}-db-sg"
    Project = var.prefix
  }
}

resource "aws_vpc_security_group_ingress_rule" "db_from_app" {
  security_group_id            = aws_security_group.db.id
  referenced_security_group_id = aws_security_group.app.id
  ip_protocol                  = "tcp"
  from_port                    = 3306
  to_port                      = 3306
  description                  = "MySQL from the app tier"

  tags = {
    Name    = "${var.prefix}-db-from-app"
    Project = var.prefix
  }
}

resource "aws_vpc_security_group_ingress_rule" "db_from_self" {
  security_group_id            = aws_security_group.db.id
  referenced_security_group_id = aws_security_group.db.id
  ip_protocol                  = "tcp"
  from_port                    = 3306
  to_port                      = 3306
  description                  = "MySQL replication from the peer"

  tags = {
    Name    = "${var.prefix}-db-from-self"
    Project = var.prefix
  }
}

# Stateless second layer. NACLs cannot reference security groups, so the
# allows are the app and db subnet CIDRs. Implicit deny covers everything else.
resource "aws_network_acl" "db" {
  vpc_id = aws_vpc.this.id

  subnet_ids = [for key in local.zone_keys : aws_subnet.this["db-${key}"].id]

  tags = {
    Name    = "${var.prefix}-db-nacl"
    Project = var.prefix
  }
}

locals {
  db_nacl_mysql_sources = {
    app_a = { rule = 100, cidr = var.app_subnet_cidrs[0] }
    app_b = { rule = 110, cidr = var.app_subnet_cidrs[1] }
    db_a  = { rule = 120, cidr = var.db_subnet_cidrs[0] }
    db_b  = { rule = 130, cidr = var.db_subnet_cidrs[1] }
  }

  db_nacl_ephemeral_destinations = {
    app_a = { rule = 100, cidr = var.app_subnet_cidrs[0] }
    app_b = { rule = 110, cidr = var.app_subnet_cidrs[1] }
    db_a  = { rule = 120, cidr = var.db_subnet_cidrs[0] }
    db_b  = { rule = 130, cidr = var.db_subnet_cidrs[1] }
  }

  # Return traffic for MySQL replication initiated by the replica (200-230 band).
  db_nacl_replication_return_sources = {
    db_a = { rule = 200, cidr = var.db_subnet_cidrs[0] }
    db_b = { rule = 210, cidr = var.db_subnet_cidrs[1] }
  }
}

resource "aws_network_acl_rule" "db_ingress_mysql" {
  for_each = local.db_nacl_mysql_sources

  network_acl_id = aws_network_acl.db.id
  rule_number    = each.value.rule
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = each.value.cidr
  from_port      = 3306
  to_port        = 3306
}

resource "aws_network_acl_rule" "db_egress_ephemeral" {
  for_each = local.db_nacl_ephemeral_destinations

  network_acl_id = aws_network_acl.db.id
  rule_number    = each.value.rule
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = each.value.cidr
  from_port      = 1024
  to_port        = 65535
}

resource "aws_network_acl_rule" "db_egress_mysql" {
  for_each = local.db_nacl_mysql_sources

  network_acl_id = aws_network_acl.db.id
  rule_number    = each.value.rule + 100
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = each.value.cidr
  from_port      = 3306
  to_port        = 3306
}

resource "aws_network_acl_rule" "db_ingress_replication_return" {
  for_each = local.db_nacl_replication_return_sources

  network_acl_id = aws_network_acl.db.id
  rule_number    = each.value.rule
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = each.value.cidr
  from_port      = 1024
  to_port        = 65535
}

# Stateless NACL exception when NAT is enabled: outbound HTTPS (443) to
# 0.0.0.0/0 requires allowing return ephemeral ports (1024-65535) inbound from
# 0.0.0.0/0. The DB security group is stateful and still blocks all inbound.
resource "aws_network_acl_rule" "db_egress_https" {
  count = var.enable_nat ? 1 : 0

  network_acl_id = aws_network_acl.db.id
  rule_number    = 300
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 443
  to_port        = 443
}

resource "aws_network_acl_rule" "db_ingress_https_return" {
  count = var.enable_nat ? 1 : 0

  network_acl_id = aws_network_acl.db.id
  rule_number    = 300
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 1024
  to_port        = 65535
}
