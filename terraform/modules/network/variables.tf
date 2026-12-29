variable "environment" {
  type = string
}
variable "vpc_name" {
  type = string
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

variable "create_nat_gateway" {
  type        = bool
  default     = true
  description = "Enable NAT Gateway for private subnets"
}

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

variable "public_subnet_name" {
  type        = string
  description = "Key of the public subnet used for the NAT Gateway and public route table"
}

variable "eks_subnet_names" {
  type        = list(string)
  description = "Keys of the EKS node subnets"
}

variable "rds_subnet_names" {
  type        = list(string)
  description = "Keys of the RDS subnet group subnets"
}