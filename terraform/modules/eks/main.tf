resource "aws_eks_cluster" "main" {
  name     = var.eks_cluster_name
  role_arn = var.eks_role_arn
  version  = var.eks_cluster_version

  access_config {
    authentication_mode = "API"
  }

  vpc_config {
    subnet_ids              = var.eks_subnet_ids
    endpoint_public_access  = false
    endpoint_private_access = true
    security_group_ids      = var.eks_security_group_ids
  }

  tags = {
    Name        = var.eks_cluster_name
    Environment = var.environment
  }
}

# As tags do node group não chegam às instâncias EC2 nem aos discos que o EKS cria.
# O launch template aplica as tags de FinOps (default_tags) aos dois.
data "aws_default_tags" "current" {}

resource "aws_launch_template" "nodes" {
  for_each = { for ng in var.eks_node_groups : ng.name => ng }

  name_prefix = "${each.value.name}-"

  # Mesmos valores que o EKS usa sem launch template
  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  dynamic "tag_specifications" {
    for_each = ["instance", "volume"]
    content {
      resource_type = tag_specifications.value
      tags = merge(data.aws_default_tags.current.tags, {
        Name = each.value.name
      })
    }
  }
}

# Node groups
resource "aws_eks_node_group" "nodes" {
  for_each = { for ng in var.eks_node_groups : ng.name => ng }

  cluster_name    = aws_eks_cluster.main.name
  node_group_name = each.value.name
  node_role_arn   = var.eks_role_arn
  subnet_ids      = var.eks_subnet_ids

  scaling_config {
    desired_size = each.value.desired_size
    min_size     = each.value.min_size
    max_size     = each.value.max_size
  }

  update_config {
    max_unavailable = 1
  }

  launch_template {
    id      = aws_launch_template.nodes[each.key].id
    version = aws_launch_template.nodes[each.key].latest_version
  }

  instance_types = [each.value.instance_type]
  capacity_type  = var.eks_capacity_type

  tags = {
    Name        = each.value.name
    Environment = var.environment
  }
}

resource "aws_eks_access_entry" "voclabs" {
  cluster_name  = aws_eks_cluster.main.name
  principal_arn = var.eks_principal_arn
  type          = "STANDARD"
}

resource "aws_eks_access_policy_association" "voclabs_admin" {
  cluster_name  = aws_eks_cluster.main.name
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
  principal_arn = aws_eks_access_entry.voclabs.principal_arn

  access_scope {
    type = "cluster"
  }
}

resource "aws_eks_addon" "kube_state_metrics" {
  cluster_name                = aws_eks_cluster.main.name
  addon_name                  = "kube-state-metrics"
  addon_version               = "v2.20.0-eksbuild.10"
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"
}

resource "aws_eks_addon" "metrics_server" {
  cluster_name                = aws_eks_cluster.main.name
  addon_name                  = "metrics-server"
  addon_version               = "v0.9.0-eksbuild.14"
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"
}