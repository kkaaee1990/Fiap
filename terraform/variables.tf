### TAGS
variable "environment" {
  type = string
}

### REGION
variable "aws_region" {
  type = string
}

variable "aws_profile" {
  description = "AWS CLI profile; leave empty to use environment or Academy credentials."
  type        = string
  default     = ""
}

### NETWORK
variable "vpc_name" {
  type = string
}

variable "vpc_cidr_block" {
  type = string
}

variable "vpc_instance_tenancy" {
  type = string
}

variable "subnets" {
  type = map(object({
    cidr = string
    az   = string
  }))
  description = "Map with name, CIDR and AZ for each subnet"
}

variable "igw_name" {
  type = string
}
variable "eip_name" {
  type = string
}
variable "nat_gateway_name" {
  type = string
}
variable "route_table_public_name" {
  type = string
}
variable "route_table_private_name" {
  type = string
}

variable "create_nat_gateway" {
  type        = bool
  default     = true
  description = "Enable NAT Gateway for private subnets"
}

### SECURITY GROUP
variable "security_group_private_name" {
  type        = string
  description = "Description of the private security group"
}

variable "security_group_private_description" {
  type        = string
  description = "Description of the private security group"
}

variable "security_group_public_name" {
  type        = string
  description = "Description of the public security group"
}

variable "security_group_public_description" {
  type        = string
  description = "Description of the public security group"
}

variable "security_group_private_ingress_rules" {
  type = list(object({
    description     = string
    from_port       = number
    to_port         = number
    protocol        = string
    cidr_blocks     = optional(list(string), [])
    security_groups = optional(list(string), [])
    use_public_security_group = optional(bool, false)
  }))
  default     = []
  description = "Ingress rules for the private security group"
}

variable "security_group_public_ingress_rules" {
  type = list(object({
    description     = string
    from_port       = number
    to_port         = number
    protocol        = string
    cidr_blocks     = optional(list(string), [])
    security_groups = optional(list(string), [])
  }))
  default     = []
  description = "Ingress rules for the public security group"
}

### SQS
variable "sqs_name" {
  type = string
}

variable "sqs_delay_seconds" {
  type = number
}

variable "sqs_max_message_size" {
  type = number
}

variable "sqs_message_retention_seconds" {
  type = number
}

variable "sqs_receive_wait_time_seconds" {
  type = number
}

variable "sqs_visibility_timeout_seconds" {
  type = number
}

variable "sqs_max_receive_count" {
  type = number
}

### RDS Postgres
variable "rds_database_instances" {
  type = list(object({
    name     = string
    db_name  = string
    username = string
    password = string
  }))
  description = "List of RDS instance definitions. The password field can be left empty and will be filled from the per-database password variables."
}

variable "rds_password_ngo_db" {
  type        = string
  sensitive   = true
  description = "Master password for the NGO database (set via TF_VAR_rds_password_ngo_db)."
}

variable "rds_password_donation_db" {
  type        = string
  sensitive   = true
  description = "Master password for the donations database (set via TF_VAR_rds_password_donation_db)."
}

variable "rds_password_grafana_db" {
  type        = string
  sensitive   = true
  description = "Master password for the Grafana database (set via TF_VAR_rds_password_grafana_db)."
}

variable "rds_allocated_storage" {
  type = number
}

variable "rds_instance_class" {
  type = string
}

variable "rds_engine" {
  type = string
}

variable "rds_engine_version" {
  type = string
}

variable "rds_parameter_group_name" {
  type = string
}

variable "rds_skip_final_snapshot" {
  type = bool
}

variable "rds_subnet_name" {
  type = string
}

variable "rds_apply_immediately" {
  type = bool
}

variable "rds_backup_retention_period" {
  type    = number
  default = 7
}

variable "rds_multi_az" {
  type    = bool
  default = false
}

variable "rds_deletion_protection" {
  type    = bool
  default = false
}

### EKS
variable "eks_cluster_name" {
  type = string
}

variable "eks_cluster_version" {
  type = string
}

variable "eks_node_groups" {
  type = list(object({
    name          = string
    instance_type = string
    desired_size  = number
    min_size      = number
    max_size      = number
  }))
}

variable "eks_role_arn" {
  type = string
}

variable "eks_principal_arn" {
  type = string
}

variable "eks_capacity_type" {
  type = string
}

### DYNAMODB
variable "dynamodb_table_name" {
  type = string
}

variable "dynamodb_billing_mode" {
  type = string
}

variable "dynamodb_read_capacity" {
  type = number
}

variable "dynamodb_write_capacity" {
  type = number
}


variable "dynamodb_global_secondary_indexes" {
  type = list(object({
    name            = string
    hash_key        = string
    range_key       = optional(string)
    projection_type = optional(string, "ALL")
  }))
  default = []
}

variable "dynamodb_point_in_time_recovery" {
  type    = bool
  default = true
}

variable "dynamodb_hash_key" {
  type = string
}

variable "dynamodb_range_key" {
  type    = string
  default = null
}

variable "dynamodb_attributes" {
  type = list(object({
    name = string
    type = string
  }))
}

### REDIS
variable "create_redis" {
  type        = bool
  default     = true
  description = "Provisiona o ElastiCache Redis (nenhum serviço usa hoje; false economiza o custo do nó)"
}

variable "redis_cluster_id" {
  type = string
}

variable "redis_engine" {
  type = string
}

variable "redis_node_type" {
  type = string
}

variable "redis_num_cache_nodes" {
  type = number
}

variable "redis_parameter_group_name" {
  type = string
}

variable "redis_port" {
  type = number
}

variable "redis_subnet_group_name" {
  type = string
}

### ECR
variable "ecr_repositories" {
  type = list(string)
}

### GITHUB RUNNER (self-hosted)
variable "github_runner_enabled" {
  type    = bool
  default = false
}

variable "github_repository" {
  type        = string
  description = "Repositório que receberá o runner (owner/repo)"
}

variable "github_runner_pat" {
  type        = string
  sensitive   = true
  default     = ""
  description = "PAT fine-grained (Administration: Read and write) — via TF_VAR_github_runner_pat / secret GH_RUNNER_PAT"

  validation {
    condition     = !var.github_runner_enabled || length(var.github_runner_pat) > 0
    error_message = "github_runner_enabled = true exige github_runner_pat (secret GH_RUNNER_PAT)."
  }
}

variable "github_runner_name" {
  type = string
}

variable "github_runner_labels" {
  type    = list(string)
  default = ["eks", "private"]
}

variable "github_runner_version" {
  type = string
}

variable "github_runner_kubectl_version" {
  type = string
}

variable "github_runner_instance_type" {
  type    = string
  default = "t3.small"
}

variable "github_runner_root_volume_size" {
  type    = number
  default = 30
}

variable "github_runner_instance_profile" {
  type    = string
  default = "LabInstanceProfile"
}
