locals {
  prefix = "${var.name}-${var.environment}"
}

module "network" {
  source = "./modules/network"

  prefix     = local.prefix
  region     = var.region
  vpc_cidr   = var.vpc_cidr
  az_count   = var.az_count
  nat_per_az = var.nat_per_az
}

module "database" {
  source = "./modules/database"

  prefix         = local.prefix
  vpc_id         = module.network.vpc_id
  subnet_ids     = module.network.database_subnet_ids
  instance_class = var.db_instance_class
  multi_az       = var.db_multi_az
  protect_data   = var.protect_data
}

module "service" {
  source = "./modules/service"

  prefix             = local.prefix
  region             = var.region
  vpc_id             = module.network.vpc_id
  public_subnet_ids  = module.network.public_subnet_ids
  private_subnet_ids = module.network.private_subnet_ids
  container_image    = var.container_image
  certificate_arn    = var.certificate_arn
  min_tasks          = var.min_tasks
  max_tasks          = var.max_tasks
  database           = module.database.connection

  permissions_boundary_arn = var.permissions_boundary_arn
}

module "monitoring" {
  source = "./modules/monitoring"

  prefix                  = local.prefix
  alert_email             = var.alert_email
  alb_arn_suffix          = module.service.alb_arn_suffix
  target_group_arn_suffix = module.service.target_group_arn_suffix
  database_identifier     = module.database.identifier
}
