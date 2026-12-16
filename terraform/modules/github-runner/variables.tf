variable "environment" {
  type = string
}

variable "runner_name" {
  type        = string
  description = "Nome do runner no GitHub (reutilizado com --replace a cada recriação)"
}

variable "github_repository" {
  type        = string
  description = "Repositório no formato owner/repo"
}

variable "github_runner_pat" {
  type        = string
  sensitive   = true
  description = "PAT fine-grained com permissão Administration: Read and write no repositório (gera o token de registro no boot)"
}

variable "runner_labels" {
  type        = list(string)
  description = "Labels extras do runner (self-hosted, Linux e X64 são adicionados pelo GitHub)"
}

variable "runner_version" {
  type = string
}

variable "kubectl_version" {
  type = string
}

variable "instance_type" {
  type = string
}

variable "root_volume_size" {
  type = number
}

variable "subnet_id" {
  type = string
}

variable "security_group_ids" {
  type = list(string)
}

variable "instance_profile_name" {
  type        = string
  description = "Instance profile da EC2 (no AWS Academy: LabInstanceProfile)"
}
