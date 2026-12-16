### TAGS
environment = "Production"

### REGION
aws_region = "us-west-2"

### NETWORK
vpc_name             = "vpc-solidary-dr"
vpc_cidr_block       = "10.20.0.0/16"
vpc_instance_tenancy = "default"
create_nat_gateway   = true
subnets = {
  "snet-prod-aks-1a" = { cidr = "10.20.0.0/23", az = "us-west-2a" }
  "snet-prod-aks-1b" = { cidr = "10.20.2.0/23", az = "us-west-2b" }
  "snet-prod-rds-1a" = { cidr = "10.20.4.0/24", az = "us-west-2a" }
  "snet-prod-rds-1b" = { cidr = "10.20.5.0/24", az = "us-west-2b" }
  "snet-prod-pve-1a" = { cidr = "10.20.6.0/24", az = "us-west-2a" }
  "snet-prod-pve-1b" = { cidr = "10.20.7.0/24", az = "us-west-2b" }
  "snet-prod-pub-1a" = { cidr = "10.20.200.0/24", az = "us-west-2a" }
}
security_group_private_name        = "solidary-dr-private"
security_group_private_description = "Security group for private network"
security_group_public_name         = "solidary-dr-public"
security_group_public_description  = "Security group for public network"
igw_name                           = "igw-solidary-dr"
eip_name                           = "eip-nat-solidary-dr"
nat_gateway_name                   = "nat-solidary-dr"
route_table_public_name            = "rt-solidary-dr-public"
route_table_private_name           = "rt-solidary-dr-private"

security_group_private_ingress_rules = [
  {
    description = "Allow traffic from VPC"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["10.20.0.0/16"]
  }
]

security_group_public_ingress_rules = []

### SQS
sqs_name                       = "solidary-donation-events-dr"
sqs_delay_seconds              = 90
sqs_max_message_size           = 2048
sqs_message_retention_seconds  = 86400
sqs_receive_wait_time_seconds  = 10
sqs_visibility_timeout_seconds = 30
sqs_max_receive_count          = 4

### RDS POSTGRES
rds_database_instances = [
  {
    name     = "rds-solidary-ngo"
    db_name  = "ngo_db"
    username = "postgres"
    password = ""
  },
  {
    name     = "rds-solidary-donation"
    db_name  = "donations_db"
    username = "postgres"
    password = ""
  },
  # Banco do Grafana (estado de dashboards/alertas). O volunteer-service usa DynamoDB, não Postgres.
  {
    name     = "rds-solidary-grafana"
    db_name  = "grafana_db"
    username = "grafana"
    password = ""
  },
]
rds_allocated_storage    = 20
rds_instance_class       = "db.t3.micro"
rds_engine               = "postgres"
rds_engine_version       = "17"
rds_parameter_group_name = "default.postgres17"
rds_skip_final_snapshot  = true
rds_subnet_name          = "rds-solidary-dr-subnets"
rds_apply_immediately    = true

# Backups automáticos (point-in-time recovery). Multi-AZ desligado para caber no orçamento.
rds_backup_retention_period = 7
rds_multi_az                = false
rds_deletion_protection     = false

### EKS
eks_cluster_name    = "eks-solidary-dr"
eks_cluster_version = "1.36"
eks_node_groups = [
  {
    name          = "solidary-dr-workers"
    instance_type = "t3.large"
    desired_size  = 2
    min_size      = 0
    max_size      = 4
  }
]
eks_role_arn      = "arn:aws:iam::451740359962:role/LabRole"
eks_principal_arn = "arn:aws:iam::451740359962:role/voclabs"
eks_capacity_type = "SPOT"

### DYNAMODB (volunteer-service)
# On-demand: paga por requisição e absorve picos imprevisíveis sem throttling
dynamodb_table_name     = "SolidaryTechVolunteers-dr"
dynamodb_billing_mode   = "PAY_PER_REQUEST"
dynamodb_read_capacity  = 0
dynamodb_write_capacity = 0
dynamodb_hash_key       = "volunteer_id"
dynamodb_range_key      = null
dynamodb_attributes = [
  {
    name = "volunteer_id"
    type = "S"
  },
  {
    name = "ngo_id"
    type = "N"
  }
]
# Consulta de voluntários por ONG (GET /volunteers/<ngo_id>) sem Scan na tabela inteira
dynamodb_global_secondary_indexes = [
  {
    name     = "ngo_id-index"
    hash_key = "ngo_id"
  }
]
dynamodb_point_in_time_recovery = true

### REDIS
# FinOps: nenhum serviço usa Redis hoje; false remove o nó cache.t4g.micro
create_redis               = true
redis_cluster_id           = "redis-solidary-dr"
redis_engine               = "redis"
redis_node_type            = "cache.t4g.micro"
redis_num_cache_nodes      = 1
redis_parameter_group_name = "default.redis7"
redis_port                 = 6379
redis_subnet_group_name    = "redis-solidary-dr-subnets"

### ECR
ecr_repositories = [
  "ngo-service-dr",
  "donation-service-dr",
  "volunteer-service-dr",
]

### GITHUB RUNNER (self-hosted na sub-rede privada)
# O PAT vem do secret GH_RUNNER_PAT (TF_VAR_github_runner_pat), nunca deste arquivo.
# Ative ao subir o DR (desative o runner de us-east-1 antes, pois os labels são os mesmos)
github_runner_enabled          = false
github_repository              = "kkaaee1990/Fiap"
github_runner_name             = "runner-solidary-dr"
github_runner_labels           = ["eks", "private"]
github_runner_version          = "2.339.0"
github_runner_kubectl_version  = "1.36.0"
github_runner_instance_type    = "t3.small"
github_runner_root_volume_size = 30
github_runner_instance_profile = "LabInstanceProfile"
