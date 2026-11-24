locals {
  name = "stackforge-${var.environment}"
  azs  = ["${var.region}a", "${var.region}b"]
}

module "network" {
  source = "../../modules/network"

  name               = local.name
  azs                = local.azs
  single_nat_gateway = true
}

module "storage" {
  source = "../../modules/storage"

  bucket_name   = "${local.name}-assets-${var.bucket_suffix}"
  force_destroy = true
}

module "database" {
  source = "../../modules/database"

  name                     = local.name
  environment              = var.environment
  vpc_id                   = module.network.vpc_id
  subnet_ids               = module.network.private_subnet_ids
  client_security_group_id = module.service.task_security_group_id

  instance_class        = "db.t4g.micro"
  multi_az              = false
  backup_retention_days = 1
  deletion_protection   = false
  skip_final_snapshot   = true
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
  desired_count      = 1
  log_retention_days = 7

  db_host       = module.database.address
  db_name       = module.database.db_name
  db_secret_arn = module.database.master_secret_arn
  bucket_arn    = module.storage.bucket_arn
  bucket_name   = module.storage.bucket_id
}
