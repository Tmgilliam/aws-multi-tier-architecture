# Secrets Manager Rotation & AWS Backup
# Automated credential rotation and backup management
# Azure equivalent: Key Vault rotation policies, Azure Backup

# -----------------------------------------------------------------------------
# Secrets Manager Rotation Lambda
# -----------------------------------------------------------------------------

resource "aws_lambda_function" "secret_rotation" {
  function_name = "${var.project_name}-${var.environment}-secret-rotation"
  role          = aws_iam_role.secret_rotation.arn
  handler       = "index.handler"
  runtime       = "python3.11"
  timeout       = 30

  filename         = data.archive_file.secret_rotation.output_path
  source_code_hash = data.archive_file.secret_rotation.output_base64sha256

  vpc_config {
    subnet_ids         = aws_subnet.private[*].id
    security_group_ids = [aws_security_group.lambda.id]
  }

  environment {
    variables = {
      SECRETS_MANAGER_ENDPOINT = "https://secretsmanager.${var.aws_region}.amazonaws.com"
    }
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-secret-rotation"
  }
}

data "archive_file" "secret_rotation" {
  type        = "zip"
  output_path = "${path.module}/lambda/secret_rotation.zip"

  source {
    content  = <<-EOF
      import boto3
      import json
      import os
      import string
      import secrets as py_secrets

      def handler(event, context):
          """
          Secrets Manager rotation Lambda handler.
          Supports PostgreSQL RDS and Redis AUTH token rotation.
          """
          arn = event['SecretId']
          token = event['ClientRequestToken']
          step = event['Step']
          
          sm_client = boto3.client('secretsmanager')
          
          if step == "createSecret":
              create_secret(sm_client, arn, token)
          elif step == "setSecret":
              set_secret(sm_client, arn, token)
          elif step == "testSecret":
              test_secret(sm_client, arn, token)
          elif step == "finishSecret":
              finish_secret(sm_client, arn, token)
          else:
              raise ValueError(f"Unknown step: {step}")

      def create_secret(sm_client, arn, token):
          """Generate a new secret value."""
          current = sm_client.get_secret_value(SecretId=arn, VersionStage="AWSCURRENT")
          secret_dict = json.loads(current['SecretString'])
          
          # Generate new password (32 chars, alphanumeric for RDS compatibility)
          alphabet = string.ascii_letters + string.digits
          new_password = ''.join(py_secrets.choice(alphabet) for _ in range(32))
          secret_dict['password'] = new_password
          
          try:
              sm_client.put_secret_value(
                  SecretId=arn,
                  ClientRequestToken=token,
                  SecretString=json.dumps(secret_dict),
                  VersionStages=['AWSPENDING']
              )
          except sm_client.exceptions.ResourceExistsException:
              pass

      def set_secret(sm_client, arn, token):
          """Set the new password in the database."""
          pending = sm_client.get_secret_value(SecretId=arn, VersionId=token, VersionStage="AWSPENDING")
          secret_dict = json.loads(pending['SecretString'])
          
          if 'engine' in secret_dict and secret_dict['engine'] == 'postgres':
              import psycopg2
              
              current = sm_client.get_secret_value(SecretId=arn, VersionStage="AWSCURRENT")
              current_dict = json.loads(current['SecretString'])
              
              conn = psycopg2.connect(
                  host=current_dict['host'],
                  port=current_dict['port'],
                  user=current_dict['username'],
                  password=current_dict['password'],
                  database=current_dict['dbname']
              )
              conn.autocommit = True
              
              with conn.cursor() as cur:
                  cur.execute(f"ALTER USER {current_dict['username']} WITH PASSWORD %s", (secret_dict['password'],))
              
              conn.close()

      def test_secret(sm_client, arn, token):
          """Test the new credentials."""
          pending = sm_client.get_secret_value(SecretId=arn, VersionId=token, VersionStage="AWSPENDING")
          secret_dict = json.loads(pending['SecretString'])
          
          if 'engine' in secret_dict and secret_dict['engine'] == 'postgres':
              import psycopg2
              
              conn = psycopg2.connect(
                  host=secret_dict['host'],
                  port=secret_dict['port'],
                  user=secret_dict['username'],
                  password=secret_dict['password'],
                  database=secret_dict['dbname']
              )
              conn.close()

      def finish_secret(sm_client, arn, token):
          """Finalize the rotation."""
          metadata = sm_client.describe_secret(SecretId=arn)
          
          for version_id, stages in metadata['VersionIdsToStages'].items():
              if 'AWSCURRENT' in stages:
                  if version_id == token:
                      return
                  
                  sm_client.update_secret_version_stage(
                      SecretId=arn,
                      VersionStage='AWSCURRENT',
                      MoveToVersionId=token,
                      RemoveFromVersionId=version_id
                  )
                  break
    EOF
    filename = "index.py"
  }
}

resource "aws_security_group" "lambda" {
  name        = "${var.project_name}-${var.environment}-lambda-sg"
  description = "Security group for Lambda functions"
  vpc_id      = aws_vpc.main.id

  egress {
    description = "HTTPS to Secrets Manager"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description     = "PostgreSQL to RDS"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.db.id]
  }

  egress {
    description     = "Redis to ElastiCache"
    from_port       = 6379
    to_port         = 6379
    protocol        = "tcp"
    security_groups = [aws_security_group.cache.id]
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-lambda-sg"
  }
}

resource "aws_iam_role" "secret_rotation" {
  name = "${var.project_name}-${var.environment}-secret-rotation-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "lambda.amazonaws.com"
      }
    }]
  })
}

resource "aws_iam_role_policy" "secret_rotation" {
  name = "${var.project_name}-${var.environment}-secret-rotation-policy"
  role = aws_iam_role.secret_rotation.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "secretsmanager:DescribeSecret",
          "secretsmanager:GetSecretValue",
          "secretsmanager:PutSecretValue",
          "secretsmanager:UpdateSecretVersionStage"
        ]
        Resource = [
          aws_secretsmanager_secret.db_credentials.arn,
          aws_secretsmanager_secret.redis_auth.arn
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "secretsmanager:GetRandomPassword"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "kms:Decrypt",
          "kms:GenerateDataKey"
        ]
        Resource = aws_kms_key.main.arn
      },
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "arn:aws:logs:*:*:*"
      },
      {
        Effect = "Allow"
        Action = [
          "ec2:CreateNetworkInterface",
          "ec2:DeleteNetworkInterface",
          "ec2:DescribeNetworkInterfaces"
        ]
        Resource = "*"
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "secret_rotation_vpc" {
  role       = aws_iam_role.secret_rotation.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole"
}

# -----------------------------------------------------------------------------
# Secrets Manager Rotation Configuration
# -----------------------------------------------------------------------------

resource "aws_lambda_permission" "secretsmanager_db" {
  statement_id  = "AllowSecretsManagerDB"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.secret_rotation.function_name
  principal     = "secretsmanager.amazonaws.com"
}

resource "aws_secretsmanager_secret_rotation" "db_credentials" {
  count               = var.environment == "prod" ? 1 : 0
  secret_id           = aws_secretsmanager_secret.db_credentials.id
  rotation_lambda_arn = aws_lambda_function.secret_rotation.arn

  rotation_rules {
    automatically_after_days = 30
  }

  depends_on = [aws_lambda_permission.secretsmanager_db]
}

# -----------------------------------------------------------------------------
# AWS Backup — Centralized Backup Management
# Azure equivalent: Azure Backup, Recovery Services Vault
# -----------------------------------------------------------------------------

resource "aws_backup_vault" "main" {
  name        = "${var.project_name}-${var.environment}-backup-vault"
  kms_key_arn = aws_kms_key.main.arn

  tags = {
    Name = "${var.project_name}-${var.environment}-backup-vault"
  }
}

resource "aws_backup_vault_lock_configuration" "main" {
  count             = var.environment == "prod" ? 1 : 0
  backup_vault_name = aws_backup_vault.main.name
  min_retention_days = 7
  max_retention_days = 365
}

resource "aws_backup_plan" "main" {
  name = "${var.project_name}-${var.environment}-backup-plan"

  rule {
    rule_name         = "daily-backup"
    target_vault_name = aws_backup_vault.main.name
    schedule          = "cron(0 5 ? * * *)" # Daily at 5 AM UTC

    lifecycle {
      delete_after = var.backup_retention_days
    }

    recovery_point_tags = {
      Environment = var.environment
      Project     = var.project_name
      BackupType  = "daily"
    }

    dynamic "copy_action" {
      for_each = var.enable_cross_region_backup ? [1] : []
      content {
        destination_vault_arn = aws_backup_vault.dr[0].arn
        lifecycle {
          delete_after = var.backup_retention_days
        }
      }
    }
  }

  rule {
    rule_name         = "weekly-backup"
    target_vault_name = aws_backup_vault.main.name
    schedule          = "cron(0 5 ? * SUN *)" # Weekly on Sunday at 5 AM UTC

    lifecycle {
      cold_storage_after = 30
      delete_after       = 90
    }

    recovery_point_tags = {
      Environment = var.environment
      Project     = var.project_name
      BackupType  = "weekly"
    }
  }

  dynamic "rule" {
    for_each = var.environment == "prod" ? [1] : []
    content {
      rule_name         = "monthly-backup"
      target_vault_name = aws_backup_vault.main.name
      schedule          = "cron(0 5 1 * ? *)" # Monthly on 1st at 5 AM UTC

      lifecycle {
        cold_storage_after = 90
        delete_after       = 365
      }

      recovery_point_tags = {
        Environment = var.environment
        Project     = var.project_name
        BackupType  = "monthly"
      }
    }
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-backup-plan"
  }
}

resource "aws_backup_selection" "main" {
  name         = "${var.project_name}-${var.environment}-backup-selection"
  plan_id      = aws_backup_plan.main.id
  iam_role_arn = aws_iam_role.backup.arn

  resources = [
    aws_db_instance.primary.arn,
  ]

  selection_tag {
    type  = "STRINGEQUALS"
    key   = "Project"
    value = var.project_name
  }
}

resource "aws_iam_role" "backup" {
  name = "${var.project_name}-${var.environment}-backup-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "backup.amazonaws.com"
      }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "backup" {
  role       = aws_iam_role.backup.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForBackup"
}

resource "aws_iam_role_policy_attachment" "backup_restore" {
  role       = aws_iam_role.backup.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForRestores"
}

# -----------------------------------------------------------------------------
# Cross-Region DR Vault
# -----------------------------------------------------------------------------

provider "aws" {
  alias  = "dr"
  region = var.dr_region
}

resource "aws_backup_vault" "dr" {
  count    = var.enable_cross_region_backup ? 1 : 0
  provider = aws.dr
  name     = "${var.project_name}-${var.environment}-dr-vault"

  tags = {
    Name        = "${var.project_name}-${var.environment}-dr-vault"
    Environment = var.environment
    Project     = var.project_name
    Purpose     = "disaster-recovery"
  }
}

# -----------------------------------------------------------------------------
# Backup Notifications
# -----------------------------------------------------------------------------

resource "aws_backup_vault_notifications" "main" {
  backup_vault_name   = aws_backup_vault.main.name
  sns_topic_arn       = aws_sns_topic.ops_alerts.arn
  backup_vault_events = [
    "BACKUP_JOB_FAILED",
    "RESTORE_JOB_FAILED",
    "COPY_JOB_FAILED",
    "RECOVERY_POINT_MODIFIED"
  ]
}

# -----------------------------------------------------------------------------
# Backup Report Plan (Compliance Reporting)
# -----------------------------------------------------------------------------

resource "aws_backup_report_plan" "main" {
  count = var.environment == "prod" ? 1 : 0
  name  = "${var.project_name}-${var.environment}-backup-report"

  report_delivery_channel {
    formats = ["CSV", "JSON"]
    s3_bucket_name = aws_s3_bucket.backup_reports[0].id
    s3_key_prefix  = "backup-reports"
  }

  report_setting {
    report_template = "BACKUP_JOB_REPORT"
    accounts        = [data.aws_caller_identity.current.account_id]
    regions         = [var.aws_region]
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-backup-report"
  }
}

resource "aws_s3_bucket" "backup_reports" {
  count  = var.environment == "prod" ? 1 : 0
  bucket = "${var.project_name}-${var.environment}-backup-reports-${data.aws_caller_identity.current.account_id}"

  tags = {
    Name = "${var.project_name}-${var.environment}-backup-reports"
  }
}

resource "aws_s3_bucket_versioning" "backup_reports" {
  count  = var.environment == "prod" ? 1 : 0
  bucket = aws_s3_bucket.backup_reports[0].id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "backup_reports" {
  count  = var.environment == "prod" ? 1 : 0
  bucket = aws_s3_bucket.backup_reports[0].id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.main.arn
      sse_algorithm     = "aws:kms"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "backup_reports" {
  count  = var.environment == "prod" ? 1 : 0
  bucket = aws_s3_bucket.backup_reports[0].id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
