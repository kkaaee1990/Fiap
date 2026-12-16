resource "aws_db_instance" "rds" {
  for_each = { for db in var.rds_database_instances : db.name => db }

  allocated_storage      = var.rds_allocated_storage
  storage_type           = "gp3"
  storage_encrypted      = true
  db_name                = each.value.db_name
  db_subnet_group_name   = aws_db_subnet_group.rds-subnet.name
  engine                 = var.rds_engine
  engine_version         = var.rds_engine_version
  identifier             = each.value.name
  instance_class         = var.rds_instance_class
  username               = each.value.username
  password               = each.value.password
  parameter_group_name   = var.rds_parameter_group_name
  vpc_security_group_ids = var.rds_vpc_security_group_ids
  publicly_accessible    = false
  multi_az               = var.rds_multi_az
  apply_immediately      = var.rds_apply_immediately

  # Backups automáticos com point-in-time recovery (RPO de ~5 min) — base do PCN
  backup_retention_period = var.rds_backup_retention_period
  backup_window           = "06:00-07:00"
  maintenance_window      = "sun:07:30-sun:08:30"
  copy_tags_to_snapshot   = true

  skip_final_snapshot       = var.rds_skip_final_snapshot
  final_snapshot_identifier = var.rds_skip_final_snapshot ? null : "${each.value.name}-final"
  deletion_protection       = var.rds_deletion_protection

  tags = {
    Name        = each.value.db_name
    Environment = var.environment
  }
}

resource "aws_db_subnet_group" "rds-subnet" {
  name       = var.rds_subnet_name
  subnet_ids = var.rds_subnet_ids

  tags = {
    Name        = var.rds_subnet_name
    Environment = var.environment
  }
}