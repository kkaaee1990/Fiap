output "vpc_id" {
  value = aws_vpc.vpc.id
}

output "subnet_ids" {
  value = values(aws_subnet.subnets)[*].id
}

output "igw_id" {
  value = aws_internet_gateway.igw.id
}

output "nat_gateway_id" {
  value = var.create_nat_gateway ? aws_nat_gateway.nat_gw[0].id : null
}

output "public_route_table_id" {
  value = aws_route_table.public.id
}

output "private_route_table_id" {
  value = aws_route_table.private.id
}

output "public_subnet_ids" {
  value = [aws_subnet.subnets[var.public_subnet_name].id]
}

output "private_subnet_ids" {
  value = [
    for name, subnet in aws_subnet.subnets : subnet.id
    if name != var.public_subnet_name
  ]
}

output "sg_private_id" {
  value = aws_security_group.sg_private.id
}

output "sg_public_id" {
  value = aws_security_group.sg_public.id
}

output "eks_subnet_ids" {
  value = [for name in var.eks_subnet_names : aws_subnet.subnets[name].id]
}

output "rds_subnet_ids" {
  value = [for name in var.rds_subnet_names : aws_subnet.subnets[name].id]
}

#output "redis_subnet_ids" {
#  value = [
#    aws_subnet.subnets["snet-prd-pve-1a"].id,
#    aws_subnet.subnets["snet-prd-pve-1b"].id,
#  ]
#}
