### AMI Ubuntu 24.04 LTS oficial (Canonical)
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720112109"]

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

data "aws_region" "current" {}

### PAT guardado no SSM (SecureString). A EC2 lê no boot e troca por um token de registro de 1h.
resource "aws_ssm_parameter" "github_pat" {
  name        = "/solidarytech/${lower(var.environment)}/github-runner/pat"
  description = "PAT usado pelo runner self-hosted para se registrar no GitHub"
  type        = "SecureString"
  value       = var.github_runner_pat

  lifecycle {
    precondition {
      condition     = length(var.github_runner_pat) > 0
      error_message = "github_runner_enabled = true exige o PAT (secret GH_RUNNER_PAT → TF_VAR_github_runner_pat)."
    }
  }

  tags = {
    Name        = "github-runner-pat"
    Environment = var.environment
  }
}

resource "aws_instance" "runner" {
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = var.instance_type
  subnet_id                   = var.subnet_id
  vpc_security_group_ids      = var.security_group_ids
  iam_instance_profile        = var.instance_profile_name
  associate_public_ip_address = false

  user_data = templatefile("${path.module}/user-data.sh.tftpl", {
    github_repository = var.github_repository
    runner_name       = var.runner_name
    runner_labels     = join(",", var.runner_labels)
    runner_version    = var.runner_version
    kubectl_version   = var.kubectl_version
    ssm_parameter     = aws_ssm_parameter.github_pat.name
    region            = data.aws_region.current.region
  })
  user_data_replace_on_change = true

  # IMDSv2 obrigatório
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    volume_type           = "gp3"
    volume_size           = var.root_volume_size
    encrypted             = true
    delete_on_termination = true
  }

  tags = {
    Name        = var.runner_name
    Environment = var.environment
    Role        = "github-actions-runner"
  }

  volume_tags = {
    Name        = var.runner_name
    Environment = var.environment
  }

  lifecycle {
    # Uma AMI nova não deve recriar o runner a cada plan
    ignore_changes = [ami]
  }
}
