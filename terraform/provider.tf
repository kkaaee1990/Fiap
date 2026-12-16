### PROVIDER
provider "aws" {
  region = var.aws_region

  # Se aws_profile ficar vazio, o provider usa a cadeia padrão do AWS CLI,
  # incluindo credenciais temporárias do AWS Academy.
  profile = var.aws_profile != "" ? var.aws_profile : null

  default_tags {
    tags = {
      Project     = "SolidaryTech"
      Environment = var.environment
      CostCenter  = "NGO-Core"
      ManagedBy   = "Terraform"
    }
  }
}
