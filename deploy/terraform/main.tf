module "network" {
  source = "./modules/network"

  prefix              = var.prefix
  vpc_cidr            = var.vpc_cidr
  public_subnet_cidrs = var.public_subnet_cidrs
  app_subnet_cidrs    = var.app_subnet_cidrs
  db_subnet_cidrs     = var.db_subnet_cidrs
  enable_nat          = var.enable_nat
}

module "cluster" {
  source = "./modules/cluster"

  prefix                = var.prefix
  vpc_id                = module.network.vpc_id
  public_subnet_ids     = module.network.public_subnet_ids
  app_subnet_ids        = module.network.app_subnet_ids
  app_subnet_cidrs      = var.app_subnet_cidrs
  app_security_group_id = module.network.app_security_group_id
  alb_security_group_id = module.network.alb_security_group_id
  instance_profile_name = module.iam.instance_profile_name
  ssm_parameter_names   = module.iam.ssm_parameter_names
  ecr_repository_url    = module.storage.ecr_repository_url
  deploy_bucket         = module.storage.files_bucket_name
  db_host               = module.database.primary_ip
  aws_region            = var.aws_region
  hpa_cpu_target        = var.hpa_cpu_target
  enable_alb            = var.enable_alb
}

module "database" {
  source = "./modules/database"

  prefix                  = var.prefix
  db_subnet_ids           = module.network.db_subnet_ids
  db_subnet_cidrs         = var.db_subnet_cidrs
  app_subnet_cidrs        = var.app_subnet_cidrs
  db_security_group_id    = module.network.db_security_group_id
  instance_profile_name   = module.iam.instance_profile_name
  lab_role_arn            = module.iam.role_arn
  backups_bucket          = module.storage.backups_bucket_name
  enable_dlm              = var.enable_dlm
  ssm_parameter_names     = module.iam.ssm_parameter_names
  backup_retention_days   = var.backup_retention_days
  rpo_minutes             = var.rpo_minutes
  rto_minutes             = var.rto_minutes
  password_min_length     = var.password_min_length
  password_require_symbol = var.password_require_symbol
}

module "storage" {
  source = "./modules/storage"

  prefix                = var.prefix
  backup_retention_days = var.backup_retention_days
}

module "iam" {
  source = "./modules/iam"

  prefix              = var.prefix
  password_min_length = var.password_min_length
}

module "monitoring" {
  source = "./modules/monitoring"

  prefix            = var.prefix
  alert_cpu_pct     = var.alert_cpu_pct
  alert_5xx_per_min = var.alert_5xx_per_min

  agent_asg_name          = module.cluster.agent_asg_name
  enable_alb              = var.enable_alb
  alb_arn_suffix          = module.cluster.alb_arn_suffix
  target_group_arn_suffix = module.cluster.target_group_arn_suffix
  alarm_email             = var.alarm_email
}
