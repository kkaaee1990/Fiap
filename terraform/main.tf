### MODULE NETWORK
module "network" {
  source                               = "./modules/network"
  vpc_cidr_block                       = var.vpc_cidr_block
  vpc_instance_tenancy                 = var.vpc_instance_tenancy
  subnets                              = var.subnets
  create_nat_gateway                   = var.create_nat_gateway
  vpc_name                             = var.vpc_name
  environment                          = var.environment
  igw_name                             = var.igw_name
  eip_name                             = var.eip_name
  nat_gateway_name                     = var.nat_gateway_name
  route_table_public_name              = var.route_table_public_name
  route_table_private_name             = var.route_table_private_name
  security_group_private_name          = var.security_group_private_name
  security_group_private_description   = var.security_group_private_description
  security_group_public_name           = var.security_group_public_name
  security_group_public_description    = var.security_group_public_description
  security_group_private_ingress_rules = var.security_group_private_ingress_rules
  security_group_public_ingress_rules  = var.security_group_public_ingress_rules
}

### MODULE SQS
module "sqs" {
  source                         = "./modules/sqs"
  environment                    = var.environment
  sqs_name                       = var.sqs_name
  sqs_delay_seconds              = var.sqs_delay_seconds
  sqs_max_message_size           = var.sqs_max_message_size
  sqs_message_retention_seconds  = var.sqs_message_retention_seconds
  sqs_receive_wait_time_seconds  = var.sqs_receive_wait_time_seconds
  sqs_visibility_timeout_seconds = var.sqs_visibility_timeout_seconds
  sqs_max_receive_count          = var.sqs_max_receive_count
}

### MODULE RDS
locals {
  rds_db_passwords = {
    "ngo_db"       = var.rds_password_ngo_db
    "donations_db" = var.rds_password_donation_db
    "grafana_db"   = var.rds_password_grafana_db
  }

  rds_instances = [for db in var.rds_database_instances : {
    name     = db.name
    db_name  = db.db_name
    username = db.username
    password = db.password != "" ? db.password : lookup(local.rds_db_passwords, db.db_name, "")
  }]
}

module "rds" {
  source                     = "./modules/rds"
  environment                = var.environment
  rds_database_instances     = local.rds_instances
  rds_allocated_storage      = var.rds_allocated_storage
  rds_instance_class         = var.rds_instance_class
  rds_engine                 = var.rds_engine
  rds_engine_version         = var.rds_engine_version
  rds_parameter_group_name   = var.rds_parameter_group_name
  rds_skip_final_snapshot    = var.rds_skip_final_snapshot
  rds_subnet_name            = var.rds_subnet_name
  rds_subnet_ids             = module.network.rds_subnet_ids
  rds_vpc_security_group_ids = [module.network.sg_private_id]
  rds_apply_immediately      = var.rds_apply_immediately

  rds_backup_retention_period = var.rds_backup_retention_period
  rds_multi_az                = var.rds_multi_az
  rds_deletion_protection     = var.rds_deletion_protection
}

### MODULE EKS
module "eks" {
  source                 = "./modules/eks"
  environment            = var.environment
  eks_cluster_name       = var.eks_cluster_name
  eks_cluster_version    = var.eks_cluster_version
  eks_subnet_ids         = module.network.eks_subnet_ids
  eks_node_groups        = var.eks_node_groups
  eks_role_arn           = var.eks_role_arn
  eks_principal_arn      = var.eks_principal_arn
  eks_security_group_ids = [module.network.sg_private_id]
  eks_capacity_type      = var.eks_capacity_type
}

### MODULE DYNAMODB
module "dynamodb" {
  source                  = "./modules/dynamodb"
  environment             = var.environment
  dynamodb_table_name     = var.dynamodb_table_name
  dynamodb_billing_mode   = var.dynamodb_billing_mode
  dynamodb_read_capacity  = var.dynamodb_read_capacity
  dynamodb_write_capacity = var.dynamodb_write_capacity
  dynamodb_hash_key       = var.dynamodb_hash_key
  dynamodb_range_key      = var.dynamodb_range_key
  dynamodb_attributes     = var.dynamodb_attributes

  dynamodb_global_secondary_indexes = var.dynamodb_global_secondary_indexes
  dynamodb_point_in_time_recovery   = var.dynamodb_point_in_time_recovery
}

### MODULE REDIS
# Opcional: nenhum microsserviço usa Redis hoje (ver recomendação FinOps no README)
moved {
  from = module.redis
  to   = module.redis[0]
}

module "redis" {
  count = var.create_redis ? 1 : 0

  source                     = "./modules/redis"
  environment                = var.environment
  redis_cluster_id           = var.redis_cluster_id
  redis_engine               = var.redis_engine
  redis_node_type            = var.redis_node_type
  redis_num_cache_nodes      = var.redis_num_cache_nodes
  redis_parameter_group_name = var.redis_parameter_group_name
  redis_port                 = var.redis_port
  redis_subnet_group_name    = var.redis_subnet_group_name
  redis_security_group_ids   = [module.network.sg_private_id]
  redis_subnet_ids           = module.network.redis_subnet_ids
}

### MODULE ECR
module "ecr" {
  source           = "./modules/ecr"
  environment      = var.environment
  ecr_repositories = var.ecr_repositories
}

### MODULE GITHUB RUNNER (self-hosted, dentro da VPC)
# O endpoint do EKS é privado: workflows que usam kubectl/helm (Argo CD, monitoring,
# New Relic) precisam de um runner com rota interna até a API do cluster.
module "github_runner" {
  count  = var.github_runner_enabled ? 1 : 0
  source = "./modules/github-runner"

  environment           = var.environment
  runner_name           = var.github_runner_name
  github_repository     = var.github_repository
  github_runner_pat     = var.github_runner_pat
  runner_labels         = var.github_runner_labels
  runner_version        = var.github_runner_version
  kubectl_version       = var.github_runner_kubectl_version
  instance_type         = var.github_runner_instance_type
  root_volume_size      = var.github_runner_root_volume_size
  subnet_id             = module.network.private_vm_subnet_ids[0]
  security_group_ids    = [module.network.sg_private_id]
  instance_profile_name = var.github_runner_instance_profile

  depends_on = [module.network]
}
