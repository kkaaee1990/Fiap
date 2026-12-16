variable "environment" {
  type = string
}

variable "rds_database_instances" {
  type = list(object({
    name     = string
    db_name  = string
    username = string
    password = string
  }))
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

variable "rds_subnet_ids" {
  type = list(string)
}

variable "rds_vpc_security_group_ids" {
  type = list(string)
}

variable "rds_apply_immediately" {
  type = bool
}
variable "rds_backup_retention_period" {
  type        = number
  default     = 7
  description = "Dias de retenção dos backups automáticos (0 desativa; o PCN exige > 0)"
}

variable "rds_multi_az" {
  type        = bool
  default     = false
  description = "Standby síncrono em outra AZ (dobra o custo da instância)"
}

variable "rds_deletion_protection" {
  type    = bool
  default = false
}
