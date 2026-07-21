# Security Lake — Centralized Security Data Lake
# NIST CSF: DE.AE (Security event aggregation), DE.CM (Continuous monitoring)
# NIST CSF: RS.AN (Analysis for incident response)
# CIS AWS Foundations: 3.x (Logging and Monitoring)
# PCI-DSS: 10.x (Track and monitor all access)
# ISO 27001: A.12.4 (Logging and monitoring)
# SOC 2: CC7.2 (Monitoring), CC7.3 (Evaluation)

# -----------------------------------------------------------------------------
# Amazon Security Lake — Centralized Security Data
# Azure equivalent: Microsoft Sentinel
# -----------------------------------------------------------------------------

resource "aws_securitylake_data_lake" "main" {
  count = var.enable_security_lake ? 1 : 0

  meta_store_manager_role_arn = aws_iam_role.security_lake[0].arn

  configuration {
    region = var.aws_region

    encryption_configuration {
      kms_key_id = aws_kms_key.main.arn
    }

    lifecycle_configuration {
      expiration {
        days = 365
      }

      transition {
        days          = 30
        storage_class = "STANDARD_IA"
      }

      transition {
        days          = 90
        storage_class = "ONEZONE_IA"
      }
    }
  }

  tags = {
    Name      = "${var.project_name}-${var.environment}-security-lake"
    Framework = "NIST-DE.AE,PCI-10,ISO-A.12.4,SOC2-CC7.2"
  }
}

# Security Lake IAM Role
resource "aws_iam_role" "security_lake" {
  count = var.enable_security_lake ? 1 : 0
  name  = "${var.project_name}-${var.environment}-security-lake-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "securitylake.amazonaws.com"
      }
    }]
  })

  tags = {
    Name = "${var.project_name}-${var.environment}-security-lake-role"
  }
}

resource "aws_iam_role_policy" "security_lake" {
  count = var.enable_security_lake ? 1 : 0
  name  = "${var.project_name}-${var.environment}-security-lake-policy"
  role  = aws_iam_role.security_lake[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:CreateBucket",
          "s3:PutBucketPolicy",
          "s3:PutBucketTagging",
          "s3:PutBucketVersioning",
          "s3:PutEncryptionConfiguration",
          "s3:PutBucketPublicAccessBlock",
          "s3:PutLifecycleConfiguration",
          "s3:GetBucketLocation",
          "s3:ListBucket"
        ]
        Resource = "arn:aws:s3:::aws-security-data-lake-*"
      },
      {
        Effect = "Allow"
        Action = [
          "s3:PutObject",
          "s3:GetObject",
          "s3:DeleteObject"
        ]
        Resource = "arn:aws:s3:::aws-security-data-lake-*/*"
      },
      {
        Effect = "Allow"
        Action = [
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:GenerateDataKey",
          "kms:DescribeKey"
        ]
        Resource = aws_kms_key.main.arn
      },
      {
        Effect = "Allow"
        Action = [
          "glue:CreateDatabase",
          "glue:CreateTable",
          "glue:GetDatabase",
          "glue:GetTable",
          "glue:UpdateTable",
          "glue:DeleteTable"
        ]
        Resource = [
          "arn:aws:glue:${var.aws_region}:${data.aws_caller_identity.current.account_id}:catalog",
          "arn:aws:glue:${var.aws_region}:${data.aws_caller_identity.current.account_id}:database/amazon_security_lake_*",
          "arn:aws:glue:${var.aws_region}:${data.aws_caller_identity.current.account_id}:table/amazon_security_lake_*/*"
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "lambda:InvokeFunction"
        ]
        Resource = "arn:aws:lambda:${var.aws_region}:${data.aws_caller_identity.current.account_id}:function:SecurityLake*"
      },
      {
        Effect = "Allow"
        Action = [
          "sqs:SendMessage",
          "sqs:ReceiveMessage",
          "sqs:DeleteMessage",
          "sqs:GetQueueAttributes"
        ]
        Resource = "arn:aws:sqs:${var.aws_region}:${data.aws_caller_identity.current.account_id}:SecurityLake*"
      }
    ]
  })
}

# AWS Log Sources for Security Lake
resource "aws_securitylake_aws_log_source" "cloudtrail" {
  count = var.enable_security_lake ? 1 : 0

  source {
    accounts = [data.aws_caller_identity.current.account_id]
    regions  = [var.aws_region]
    source_name    = "CLOUD_TRAIL_MGMT"
    source_version = "2.0"
  }

  depends_on = [aws_securitylake_data_lake.main]
}

resource "aws_securitylake_aws_log_source" "vpc_flow" {
  count = var.enable_security_lake ? 1 : 0

  source {
    accounts = [data.aws_caller_identity.current.account_id]
    regions  = [var.aws_region]
    source_name    = "VPC_FLOW"
    source_version = "2.0"
  }

  depends_on = [aws_securitylake_data_lake.main]
}

resource "aws_securitylake_aws_log_source" "route53" {
  count = var.enable_security_lake ? 1 : 0

  source {
    accounts = [data.aws_caller_identity.current.account_id]
    regions  = [var.aws_region]
    source_name    = "ROUTE53"
    source_version = "2.0"
  }

  depends_on = [aws_securitylake_data_lake.main]
}

resource "aws_securitylake_aws_log_source" "security_hub" {
  count = var.enable_security_lake ? 1 : 0

  source {
    accounts = [data.aws_caller_identity.current.account_id]
    regions  = [var.aws_region]
    source_name    = "SH_FINDINGS"
    source_version = "2.0"
  }

  depends_on = [aws_securitylake_data_lake.main]
}

resource "aws_securitylake_aws_log_source" "lambda" {
  count = var.enable_security_lake ? 1 : 0

  source {
    accounts = [data.aws_caller_identity.current.account_id]
    regions  = [var.aws_region]
    source_name    = "LAMBDA_EXECUTION"
    source_version = "1.0"
  }

  depends_on = [aws_securitylake_data_lake.main]
}

resource "aws_securitylake_aws_log_source" "s3_data" {
  count = var.enable_security_lake ? 1 : 0

  source {
    accounts = [data.aws_caller_identity.current.account_id]
    regions  = [var.aws_region]
    source_name    = "S3_DATA"
    source_version = "2.0"
  }

  depends_on = [aws_securitylake_data_lake.main]
}

resource "aws_securitylake_aws_log_source" "eks_audit" {
  count = var.enable_security_lake ? 1 : 0

  source {
    accounts = [data.aws_caller_identity.current.account_id]
    regions  = [var.aws_region]
    source_name    = "EKS_AUDIT"
    source_version = "2.0"
  }

  depends_on = [aws_securitylake_data_lake.main]
}

# -----------------------------------------------------------------------------
# Security Lake Subscriber (for SIEM integration)
# -----------------------------------------------------------------------------

resource "aws_securitylake_subscriber" "siem" {
  count = var.enable_security_lake && var.siem_subscriber_account_id != "" ? 1 : 0

  subscriber_name        = "${var.project_name}-${var.environment}-siem-subscriber"
  subscriber_description = "SIEM integration subscriber for security analysis"

  source {
    aws_log_source_resource {
      source_name    = "CLOUD_TRAIL_MGMT"
      source_version = "2.0"
    }
  }

  source {
    aws_log_source_resource {
      source_name    = "VPC_FLOW"
      source_version = "2.0"
    }
  }

  source {
    aws_log_source_resource {
      source_name    = "SH_FINDINGS"
      source_version = "2.0"
    }
  }

  subscriber_identity {
    external_id = var.siem_external_id
    principal   = var.siem_subscriber_account_id
  }

  access_type = "S3"

  tags = {
    Name      = "${var.project_name}-${var.environment}-siem-subscriber"
    Framework = "NIST-DE.AE-3"
  }

  depends_on = [aws_securitylake_data_lake.main]
}

# -----------------------------------------------------------------------------
# Amazon Detective — Security Investigation
# Azure equivalent: Microsoft Sentinel Investigation
# -----------------------------------------------------------------------------

resource "aws_detective_graph" "main" {
  count = var.enable_detective ? 1 : 0

  tags = {
    Name      = "${var.project_name}-${var.environment}-detective"
    Framework = "NIST-RS.AN,ISO-A.16.1.5"
  }
}

# Enable Detective data sources
resource "aws_detective_organization_admin_account" "main" {
  count      = var.enable_detective && var.is_organization_admin ? 1 : 0
  account_id = data.aws_caller_identity.current.account_id

  depends_on = [aws_detective_graph.main]
}

# -----------------------------------------------------------------------------
# Athena Integration for Security Lake Queries
# -----------------------------------------------------------------------------

resource "aws_athena_workgroup" "security" {
  count = var.enable_security_lake ? 1 : 0
  name  = "${var.project_name}-${var.environment}-security-analytics"

  configuration {
    enforce_workgroup_configuration = true

    result_configuration {
      output_location = "s3://${aws_s3_bucket.athena_results[0].id}/security-queries/"

      encryption_configuration {
        encryption_option = "SSE_KMS"
        kms_key_arn       = aws_kms_key.main.arn
      }
    }

    engine_version {
      selected_engine_version = "Athena engine version 3"
    }
  }

  tags = {
    Name      = "${var.project_name}-${var.environment}-security-workgroup"
    Framework = "NIST-RS.AN"
  }
}

resource "aws_s3_bucket" "athena_results" {
  count  = var.enable_security_lake ? 1 : 0
  bucket = "${var.project_name}-${var.environment}-athena-results-${data.aws_caller_identity.current.account_id}"

  tags = {
    Name = "${var.project_name}-${var.environment}-athena-results"
  }
}

resource "aws_s3_bucket_versioning" "athena_results" {
  count  = var.enable_security_lake ? 1 : 0
  bucket = aws_s3_bucket.athena_results[0].id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "athena_results" {
  count  = var.enable_security_lake ? 1 : 0
  bucket = aws_s3_bucket.athena_results[0].id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.main.arn
      sse_algorithm     = "aws:kms"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "athena_results" {
  count  = var.enable_security_lake ? 1 : 0
  bucket = aws_s3_bucket.athena_results[0].id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "athena_results" {
  count  = var.enable_security_lake ? 1 : 0
  bucket = aws_s3_bucket.athena_results[0].id

  rule {
    id     = "expire-query-results"
    status = "Enabled"

    expiration {
      days = 30
    }
  }
}

# Saved Athena queries for common security investigations
resource "aws_athena_named_query" "failed_logins" {
  count     = var.enable_security_lake ? 1 : 0
  name      = "${var.project_name}-failed-console-logins"
  workgroup = aws_athena_workgroup.security[0].name
  database  = "amazon_security_lake_glue_db_${var.aws_region}"

  query = <<-EOT
    SELECT 
      time,
      src_endpoint.ip as source_ip,
      actor.user.name as username,
      api.operation as event_name,
      status
    FROM amazon_security_lake_table_${var.aws_region}_cloud_trail_mgmt_2_0
    WHERE api.operation = 'ConsoleLogin'
      AND status = 'Failure'
      AND time > date_add('day', -7, current_date)
    ORDER BY time DESC
    LIMIT 100
  EOT
}

resource "aws_athena_named_query" "unusual_api_activity" {
  count     = var.enable_security_lake ? 1 : 0
  name      = "${var.project_name}-unusual-api-activity"
  workgroup = aws_athena_workgroup.security[0].name
  database  = "amazon_security_lake_glue_db_${var.aws_region}"

  query = <<-EOT
    SELECT 
      actor.user.name as username,
      api.operation as event_name,
      count(*) as event_count
    FROM amazon_security_lake_table_${var.aws_region}_cloud_trail_mgmt_2_0
    WHERE time > date_add('day', -1, current_date)
    GROUP BY actor.user.name, api.operation
    HAVING count(*) > 100
    ORDER BY event_count DESC
  EOT
}

resource "aws_athena_named_query" "vpc_rejected_traffic" {
  count     = var.enable_security_lake ? 1 : 0
  name      = "${var.project_name}-vpc-rejected-traffic"
  workgroup = aws_athena_workgroup.security[0].name
  database  = "amazon_security_lake_glue_db_${var.aws_region}"

  query = <<-EOT
    SELECT 
      src_endpoint.ip as source_ip,
      dst_endpoint.ip as dest_ip,
      dst_endpoint.port as dest_port,
      count(*) as rejection_count
    FROM amazon_security_lake_table_${var.aws_region}_vpc_flow_2_0
    WHERE status_code = 'REJECT'
      AND time > date_add('hour', -24, current_timestamp)
    GROUP BY src_endpoint.ip, dst_endpoint.ip, dst_endpoint.port
    ORDER BY rejection_count DESC
    LIMIT 50
  EOT
}

# -----------------------------------------------------------------------------
# Variables for Security Lake
# -----------------------------------------------------------------------------

variable "enable_security_lake" {
  description = "Enable Amazon Security Lake"
  type        = bool
  default     = false
}

variable "enable_detective" {
  description = "Enable Amazon Detective"
  type        = bool
  default     = false
}

variable "is_organization_admin" {
  description = "Whether this account is the Organizations admin"
  type        = bool
  default     = false
}

variable "siem_subscriber_account_id" {
  description = "AWS account ID for SIEM subscriber"
  type        = string
  default     = ""
}

variable "siem_external_id" {
  description = "External ID for SIEM subscriber authentication"
  type        = string
  default     = ""
}
