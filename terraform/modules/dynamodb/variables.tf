variable "environment" {
  type = string
}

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

variable "dynamodb_hash_key" {
  type = string
}

variable "dynamodb_range_key" {
  type    = string
  default = null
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

variable "dynamodb_attributes" {
  type = list(object({
    name = string
    type = string
  }))
}

