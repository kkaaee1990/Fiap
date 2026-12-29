### TAGS
environment = "Production"

### REGION
aws_region = "us-east-1"

### NETWORK
vpc_name               = "vpc-prd-solidary"
vpc_cidr_block         = "10.0.0.0/16"
vpc_instance_tenancy   = "default"
create_nat_gateway = true
subnets = {
  "snet-prd-aks-1a" = { cidr = "10.0.0.0/23", az = "us-east-1a" }
  "snet-prd-aks-1b" = { cidr = "10.0.2.0/23", az = "us-east-1b" }
  "snet-prd-rds-1a" = { cidr = "10.0.4.0/24", az = "us-east-1a" }
  "snet-prd-rds-1b" = { cidr = "10.0.5.0/24", az = "us-east-1b" }
  "snet-prd-pve-1a" = { cidr = "10.0.6.0/24", az = "us-east-1a" }
  "snet-prd-pve-1b" = { cidr = "10.0.7.0/24", az = "us-east-1b" }
  "snet-prd-pub-1a" = { cidr = "10.0.200.0/24", az = "us-east-1a" }
}
security_group_private_name        = "nsg-prd-solidary-private"
security_group_private_description = "Security group for private network"
security_group_public_name         = "nsg-prd-solidary-public"
security_group_public_description  = "Security group for public network"
igw_name                        = "igw-prd-solidary"
eip_name                        = "eip-nat-prd-solidary"
nat_gateway_name                = "nat-prd-solidary"
route_table_public_name         = "rt-prd-solidary-public"
route_table_private_name        = "rt-prd-solidary-private"

public_subnet_name = "snet-prd-pub-1a"
eks_subnet_names   = ["snet-prd-aks-1a", "snet-prd-aks-1b"]
rds_subnet_names   = ["snet-prd-rds-1a", "snet-prd-rds-1b"]

security_group_private_ingress_rules = [
  {
    description  = "Allow HTTPS from SG Public"
    from_port    = 443
    to_port      = 443
    protocol     = "tcp"
    is_sg_public = true
  },
  {
    description  = "Allow Postgres from SG Public"
    from_port    = 5432
    to_port      = 5432
    protocol     = "tcp"
    is_sg_public = true
  },
  {
    description = "Allow traffic from VPC"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["10.0.0.0/16"]
  }
]

security_group_public_ingress_rules = [
  {
    description = "Allow HTTP from internet"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["45.166.204.142/32"]
  },
  {
    description = "Allow HTTPS from internet"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["45.166.204.142/32"]
  },
  {
    description = "Allow SSH from internet"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["45.166.204.142/32"]
  }
]

### EC2
ec2_instance_name               = "ec2-prd-solidary-01"
ec2_ami_id                      = "ami-025d99823a4caad37"
ec2_instance_type               = "t3.micro"
ec2_associate_public_ip_address = true
ec2_key_name                    = "ec2-prd-iac-key"
ec2_monitoring                  = false
ec2_root_volume_size            = 8
ec2_root_volume_type            = "gp3"
ec2_encrypted                   = true
ec2_delete_on_termination       = true

### SQS
sqs_name                       = "sqs-prd-solidary-donations"
sqs_delay_seconds              = 90
sqs_max_message_size           = 2048
sqs_message_retention_seconds  = 86400
sqs_receive_wait_time_seconds  = 10
sqs_visibility_timeout_seconds = 30
sqs_max_receive_count          = 4

### RDS POSTGRES
rds_database_instances = [
  {
    name     = "rds-prd-solidary-ngo"
    db_name  = "ngo_db"
    username = "postgres"
    password = ""
  },
  {
    name     = "rds-prd-solidary-donation"
    db_name  = "donation_db"
    username = "postgres"
    password = ""
  },
  {
    name     = "rds-prd-solidary-grafana"
    db_name  = "grafana_db"
    username = "postgres"
    password = ""
  },
]
rds_allocated_storage    = 20
rds_instance_class       = "db.t3.micro"
rds_engine               = "postgres"
rds_engine_version       = "17"
rds_parameter_group_name = "default.postgres17"
rds_skip_final_snapshot  = true
rds_subnet_name          = "rds-prd-solidary-subnet-group"
rds_apply_immediately    = true

### EKS
eks_cluster_name    = "eks-prd-solidary"
eks_cluster_version = "1.37"
eks_node_groups = [
  {
    name          = "eks-prd-nodepool-solidary"
    instance_type = "t3.large"
    desired_size  = 1
    min_size      = 0
    max_size      = 4
  }
]
eks_role_arn      = "arn:aws:iam::668297135165:role/LabRole"
eks_principal_arn = "arn:aws:iam::668297135165:role/voclabs"
eks_capacity_type = "ON_DEMAND"

### DYNAMODB
dynamodb_table_name     = "prd-solidarytechvolunteers"
dynamodb_billing_mode   = "PROVISIONED"
dynamodb_read_capacity  = 1
dynamodb_write_capacity = 1
dynamodb_hash_key       = "event_id"
dynamodb_range_key      = null
dynamodb_attributes = [
  {
    name = "event_id"
    type = "S"
  }
]

### ECR
ecr_repositories = [
  "ngo-service",
  "donation-service",
  "volunteer-service",
  "helm/microservice",
]

### REDIS
#redis_cluster_id           = "redis-solidary-prd"
#redis_engine               = "redis"
#redis_node_type            = "cache.t4g.micro"
#redis_num_cache_nodes      = 1
#redis_parameter_group_name = "default.redis7"
#redis_port                 = 6379
#redis_subnet_group_name    = "redis-solidary-prd-subnets"