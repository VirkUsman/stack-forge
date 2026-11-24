locals {
  name = "stackforge-${var.environment}"
  azs  = ["${var.region}a", "${var.region}b", "${var.region}c"]
}

module "network" {
  source = "../../modules/network"

  name               = local.name
  azs                = local.azs
  single_nat_gateway = false
}

module "storage" {
  source = "../../modules/storage"

  bucket_name             = "${local.name}-assets-${var.bucket_suffix}"
  force_destroy           = false
  noncurrent_version_days = 90
}

module "database" {
  source = "../../modules/database"

  name                     = local.name
  environment              = var.environment
  vpc_id                   = module.network.vpc_id
  subnet_ids               = module.network.private_subnet_ids
  client_security_group_id = module.service.task_security_group_id

  instance_class        = "db.m7g.large"
  allocated_storage_gb  = 50
  multi_az              = true
  backup_retention_days = 14
  deletion_protection   = true
  skip_final_snapshot   = false
}

module "service" {
  source = "../../modules/service"

  name               = local.name
  environment        = var.environment
  region             = var.region
  vpc_id             = module.network.vpc_id
  public_subnet_ids  = module.network.public_subnet_ids
  private_subnet_ids = module.network.private_subnet_ids

  image              = var.image
  ecr_repository_arn = var.ecr_repository_arn
  cpu                = 512
  memory             = 1024
  desired_count      = 2
  certificate_arn    = var.certificate_arn
  log_retention_days = 90

  db_host       = module.database.address
  db_name       = module.database.db_name
  db_secret_arn = module.database.master_secret_arn
  bucket_arn    = module.storage.bucket_arn
  bucket_name   = module.storage.bucket_id
}
