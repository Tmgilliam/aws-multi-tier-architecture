# Data Protection — Amazon Macie, Data Classification
# NIST CSF: PR.DS-1 (Data at rest), PR.DS-5 (Protections against data leaks)
# NIST CSF: ID.AM-5 (Resource classification)
# CIS AWS Foundations: 2.1.1 (S3 bucket security)
# PCI-DSS: 3.4 (Render PAN unreadable), 4.2 (Protect cardholder data)
# ISO 27001: A.8.2 (Information classification), A.8.3 (Media handling)
# SOC 2: CC6.1 (Logical access), PI1.3 (Data protection)
# HIPAA: 164.312(a)(1) (Access control), 164.312(e)(1) (Transmission security)

# -----------------------------------------------------------------------------
# Amazon Macie — Sensitive Data Discovery
# Azure equivalent: Microsoft Purview, Azure Information Protection
# -----------------------------------------------------------------------------

resource "aws_macie2_account" "main" {
  finding_publishing_frequency = "FIFTEEN_MINUTES"
  status                       = "ENABLED"
}

# Macie classification job for S3 buckets
resource "aws_macie2_classification_job" "sensitive_data_scan" {
  depends_on = [aws_macie2_account.main]

  name                       = "${var.project_name}-${var.environment}-sensitive-data-scan"
  description                = "Scan for PII, PHI, and financial data in S3 buckets"
  job_type                   = "SCHEDULED"
  initial_run                = true
  sampling_percentage        = var.environment == "prod" ? 100 : 25

  schedule_frequency {
    weekly_schedule {
      day_of_week = "SUNDAY"
    }
  }

  s3_job_definition {
    bucket_definitions {
      account_id = data.aws_caller_identity.current.account_id
      buckets = [
        aws_s3_bucket.cloudtrail.id,
        aws_s3_bucket.config.id,
        aws_s3_bucket.compliance_reports.id
      ]
    }

    scoping {
      includes {
        and {
          simple_scope_term {
            comparator = "CONTAINS"
            key        = "OBJECT_KEY"
            values     = ["*"]
          }
        }
      }

      excludes {
        and {
          simple_scope_term {
            comparator = "STARTS_WITH"
            key        = "OBJECT_KEY"
            values     = [".git/", "node_modules/", "__pycache__/"]
          }
        }
      }
    }
  }

  tags = {
    Name      = "${var.project_name}-${var.environment}-macie-job"
    Framework = "NIST-PR.DS-5,PCI-3.4,ISO-A.8.2,HIPAA"
  }
}

# Custom data identifiers for business-specific patterns
resource "aws_macie2_custom_data_identifier" "employee_id" {
  depends_on = [aws_macie2_account.main]

  name                   = "${var.project_name}-${var.environment}-employee-id"
  description            = "Custom identifier for internal employee IDs"
  regex                  = "EMP-[0-9]{6}"
  maximum_match_distance = 50

  keywords = ["employee", "emp_id", "staff_id", "worker"]

  tags = {
    Name      = "${var.project_name}-${var.environment}-employee-id-identifier"
    Framework = "ISO-A.8.2,NIST-ID.AM-5"
  }
}

resource "aws_macie2_custom_data_identifier" "internal_account" {
  depends_on = [aws_macie2_account.main]

  name                   = "${var.project_name}-${var.environment}-internal-account"
  description            = "Custom identifier for internal account numbers"
  regex                  = "ACCT-[A-Z]{2}[0-9]{8}"
  maximum_match_distance = 50

  keywords = ["account", "acct", "customer_id"]

  tags = {
    Name      = "${var.project_name}-${var.environment}-account-identifier"
    Framework = "PCI-3.4,ISO-A.8.2"
  }
}

# EventBridge rule for Macie findings
resource "aws_cloudwatch_event_rule" "macie_findings" {
  name        = "${var.project_name}-${var.environment}-macie-findings"
  description = "Capture Macie sensitive data findings"

  event_pattern = jsonencode({
    source      = ["aws.macie"]
    detail-type = ["Macie Finding"]
    detail = {
      severity = {
        description = ["High", "Critical"]
      }
    }
  })

  tags = {
    Name      = "${var.project_name}-${var.environment}-macie-events"
    Framework = "NIST-DE.CM-1,PCI-3.4,ISO-A.8.2"
  }
}

resource "aws_cloudwatch_event_target" "macie_to_sns" {
  rule      = aws_cloudwatch_event_rule.macie_findings.name
  target_id = "SendToSNS"
  arn       = aws_sns_topic.security_alerts.arn

  input_transformer {
    input_paths = {
      severity   = "$.detail.severity.description"
      bucket     = "$.detail.resourcesAffected.s3Bucket.name"
      objectKey  = "$.detail.resourcesAffected.s3Object.key"
      dataType   = "$.detail.classificationDetails.result.sensitiveData[0].category"
      count      = "$.detail.classificationDetails.result.sensitiveData[0].totalCount"
    }
    input_template = "\"Macie Finding [<severity>]: Sensitive data (<dataType>) found in s3://<bucket>/<objectKey>. Count: <count>\""
  }
}

# -----------------------------------------------------------------------------
# S3 Bucket Data Classification Tags
# Enforce tagging for data classification
# -----------------------------------------------------------------------------

resource "aws_config_config_rule" "s3_bucket_tagging" {
  name = "${var.project_name}-${var.environment}-s3-classification-tags"

  source {
    owner             = "AWS"
    source_identifier = "REQUIRED_TAGS"
  }

  input_parameters = jsonencode({
    tag1Key   = "DataClassification"
    tag1Value = "Public,Internal,Confidential,Restricted"
    tag2Key   = "Environment"
    tag3Key   = "Owner"
  })

  scope {
    compliance_resource_types = ["AWS::S3::Bucket"]
  }

  depends_on = [aws_config_configuration_recorder_status.main]

  tags = {
    Name      = "${var.project_name}-${var.environment}-s3-tags-check"
    Framework = "ISO-A.8.2.1,NIST-ID.AM-5"
  }
}

# -----------------------------------------------------------------------------
# S3 Object Lock for Compliance (WORM)
# For audit logs that must be immutable
# -----------------------------------------------------------------------------

resource "aws_s3_bucket" "compliance_vault" {
  count  = var.environment == "prod" ? 1 : 0
  bucket = "${var.project_name}-${var.environment}-compliance-vault-${data.aws_caller_identity.current.account_id}"

  object_lock_enabled = true

  tags = {
    Name               = "${var.project_name}-${var.environment}-compliance-vault"
    DataClassification = "Restricted"
    Framework          = "SEC-17a-4,PCI-10.7,ISO-A.12.4.1"
  }
}

resource "aws_s3_bucket_object_lock_configuration" "compliance_vault" {
  count  = var.environment == "prod" ? 1 : 0
  bucket = aws_s3_bucket.compliance_vault[0].id

  rule {
    default_retention {
      mode = "GOVERNANCE"
      days = 365
    }
  }
}

resource "aws_s3_bucket_versioning" "compliance_vault" {
  count  = var.environment == "prod" ? 1 : 0
  bucket = aws_s3_bucket.compliance_vault[0].id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "compliance_vault" {
  count  = var.environment == "prod" ? 1 : 0
  bucket = aws_s3_bucket.compliance_vault[0].id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.main.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "compliance_vault" {
  count  = var.environment == "prod" ? 1 : 0
  bucket = aws_s3_bucket.compliance_vault[0].id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# -----------------------------------------------------------------------------
# RDS Enhanced Data Protection
# Additional encryption and access controls
# -----------------------------------------------------------------------------

resource "aws_config_config_rule" "rds_encryption_enabled" {
  name = "${var.project_name}-${var.environment}-rds-encryption"

  source {
    owner             = "AWS"
    source_identifier = "RDS_STORAGE_ENCRYPTED"
  }

  depends_on = [aws_config_configuration_recorder_status.main]

  tags = {
    Name      = "${var.project_name}-${var.environment}-rds-encryption-check"
    Framework = "NIST-PR.DS-1,PCI-3.4,ISO-A.10.1"
  }
}

resource "aws_config_config_rule" "rds_snapshot_encryption" {
  name = "${var.project_name}-${var.environment}-rds-snapshot-encryption"

  source {
    owner             = "AWS"
    source_identifier = "RDS_SNAPSHOT_ENCRYPTED"
  }

  depends_on = [aws_config_configuration_recorder_status.main]

  tags = {
    Name      = "${var.project_name}-${var.environment}-rds-snapshot-check"
    Framework = "NIST-PR.DS-1,PCI-3.4"
  }
}

# -----------------------------------------------------------------------------
# EBS Volume Encryption Enforcement
# -----------------------------------------------------------------------------

resource "aws_ebs_encryption_by_default" "enabled" {
  enabled = true
}

resource "aws_ebs_default_kms_key" "main" {
  key_arn = aws_kms_key.main.arn
}

# -----------------------------------------------------------------------------
# Data Retention Policy Documentation
# Outputs for compliance documentation
# -----------------------------------------------------------------------------

locals {
  data_retention_policy = {
    cloudtrail_logs = {
      standard_ia_days = 90
      glacier_days     = 365
      expiration_days  = 2555
      framework        = "PCI-10.7,ISO-A.12.4.1,SOC2-A1.1"
    }
    config_snapshots = {
      retention_days = 2555
      framework      = "PCI-10.7,ISO-A.12.4.1"
    }
    rds_backups = {
      automated_days = 35
      manual_days    = 365
      framework      = "ISO-A.12.3,NIST-PR.IP-4"
    }
    application_logs = {
      retention_days = var.environment == "prod" ? 90 : 30
      framework      = "PCI-10.7,ISO-A.12.4"
    }
    compliance_vault = {
      lock_mode    = "GOVERNANCE"
      lock_days    = 365
      framework    = "SEC-17a-4,PCI-10.7"
    }
  }
}

# -----------------------------------------------------------------------------
# Macie Findings Member Configuration
# For multi-account setups
# -----------------------------------------------------------------------------

resource "aws_macie2_member" "delegated" {
  count = var.enable_macie_delegation ? 1 : 0

  depends_on          = [aws_macie2_account.main]
  account_id          = var.delegated_admin_account_id
  email               = var.delegated_admin_email
  invitation_message  = "Please accept Macie membership for centralized data protection monitoring"
  invite              = true

  tags = {
    Name      = "${var.project_name}-${var.environment}-macie-member"
    Framework = "ISO-A.8.2"
  }
}

# -----------------------------------------------------------------------------
# Variables for Data Protection
# -----------------------------------------------------------------------------

variable "enable_macie_delegation" {
  description = "Enable Macie delegation for multi-account"
  type        = bool
  default     = false
}

variable "delegated_admin_account_id" {
  description = "Delegated admin account ID for Macie"
  type        = string
  default     = ""
}

variable "delegated_admin_email" {
  description = "Delegated admin email for Macie"
  type        = string
  default     = ""
}
