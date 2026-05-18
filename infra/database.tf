# Pre-wired: RDS Postgres + Secrets Manager + subnet group + parameter group + SG.
#
# # TODO (candidate, in compute.tf): reference the Secrets Manager ARN from your
# task definition's `secrets:` block. The password never leaves Secrets Manager —
# ECS resolves it into an env var at task launch.

resource "random_password" "db" {
  length           = 32
  special          = true
  override_special = "!#$%&*()-_=+[]{}<>:?"
}

resource "aws_db_subnet_group" "main" {
  name       = "${var.name_prefix}-db-subnets"
  subnet_ids = aws_subnet.private[*].id

  tags = { Name = "${var.name_prefix}-db-subnets" }
}

resource "aws_db_parameter_group" "main" {
  name   = "${var.name_prefix}-pg16"
  family = "postgres16"

  parameter {
    name  = "rds.force_ssl"
    value = "1"
  }

  parameter {
    name         = "log_statement"
    value        = "ddl"
    apply_method = "pending-reboot"
  }
}

resource "aws_security_group" "db" {
  name        = "${var.name_prefix}-db"
  description = "RDS Postgres — ingress from the ECS task SG only"
  vpc_id      = aws_vpc.main.id

  # NOTE: ingress is NOT wired here. You add it in compute.tf as a
  # `aws_security_group_rule` once you've created the ECS task SG, so the
  # rule references that SG's ID directly (not a CIDR). This avoids a circular
  # SG dependency.

  egress {
    description = "All outbound. RDS does not initiate connections, but every SG still requires an egress rule."
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "${var.name_prefix}-db-sg" }
}

resource "aws_kms_key" "rds" {
  description             = "${var.name_prefix} RDS storage encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  tags                    = { Name = "${var.name_prefix}-rds-kms" }
}

resource "aws_kms_alias" "rds" {
  name          = "alias/${var.name_prefix}-rds"
  target_key_id = aws_kms_key.rds.key_id
}

resource "aws_db_instance" "main" {
  identifier              = "${var.name_prefix}-pg"
  engine                  = "postgres"
  engine_version          = "16.3"
  instance_class          = var.rds_instance_class
  allocated_storage       = 20
  storage_type            = "gp3"
  storage_encrypted       = true
  kms_key_id              = aws_kms_key.rds.arn
  db_subnet_group_name    = aws_db_subnet_group.main.name
  parameter_group_name    = aws_db_parameter_group.main.name
  vpc_security_group_ids  = [aws_security_group.db.id]
  db_name                 = "messages"
  username                = "appuser"
  password                = random_password.db.result
  backup_retention_period = 7
  skip_final_snapshot     = true  # take-home only; production = false + final_snapshot_identifier
  deletion_protection     = false # take-home only; production = true
  publicly_accessible     = false
  apply_immediately       = true

  tags = { Name = "${var.name_prefix}-rds" }
}

# Secrets Manager secret holding the RDS master password.
# YOUR task definition references this via `secrets: [{ name: DATABASE_PASSWORD, valueFrom: <arn> }]`.
resource "aws_secretsmanager_secret" "db_password" {
  name                    = "${var.name_prefix}/rds/master-password"
  description             = "RDS master password for ${var.name_prefix}"
  recovery_window_in_days = 0 # take-home only; production = 7+

  tags = { Name = "${var.name_prefix}-db-password" }
}

resource "aws_secretsmanager_secret_version" "db_password" {
  secret_id     = aws_secretsmanager_secret.db_password.id
  secret_string = random_password.db.result
}
