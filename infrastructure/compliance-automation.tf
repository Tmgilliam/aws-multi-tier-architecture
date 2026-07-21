# Compliance Automation — AWS Audit Manager, Config Conformance Packs
# NIST CSF: ID.GV (Governance), DE.CM (Security Continuous Monitoring)
# CIS AWS Foundations: Comprehensive benchmark alignment
# PCI-DSS: 12.x (Information Security Policy)
# ISO 27001: A.18 (Compliance), A.5 (Information Security Policies)
# SOC 2: CC1-CC9 (Trust Services Criteria)
# HIPAA: Administrative, Physical, Technical Safeguards

# -----------------------------------------------------------------------------
# AWS Audit Manager — Automated Compliance Evidence
# Azure equivalent: Microsoft Purview Compliance Manager
# -----------------------------------------------------------------------------

resource "aws_auditmanager_account_registration" "main" {
  kms_key = aws_kms_key.main.arn
}

# SOC 2 Type II Assessment
resource "aws_auditmanager_assessment" "soc2" {
  count = var.environment == "prod" ? 1 : 0

  depends_on = [aws_auditmanager_account_registration.main]

  name        = "${var.project_name}-${var.environment}-soc2-assessment"
  description = "SOC 2 Type II compliance assessment"

  framework_id = data.aws_auditmanager_framework.soc2.id

  assessment_reports_destination {
    destination      = "s3://${aws_s3_bucket.audit_reports[0].id}/soc2/"
    destination_type = "S3"
  }

  scope {
    aws_accounts {
      id = data.aws_caller_identity.current.account_id
    }

    aws_services {
      service_name = "ec2"
    }
    aws_services {
      service_name = "s3"
    }
    aws_services {
      service_name = "rds"
    }
    aws_services {
      service_name = "iam"
    }
    aws_services {
      service_name = "kms"
    }
    aws_services {
      service_name = "cloudtrail"
    }
    aws_services {
      service_name = "config"
    }
    aws_services {
      service_name = "guardduty"
    }
    aws_services {
      service_name = "securityhub"
    }
    aws_services {
      service_name = "wafv2"
    }
    aws_services {
      service_name = "elasticloadbalancing"
    }
    aws_services {
      service_name = "secretsmanager"
    }
  }

  roles {
    role_arn  = aws_iam_role.audit_manager.arn
    role_type = "PROCESS_OWNER"
  }

  tags = {
    Name      = "${var.project_name}-${var.environment}-soc2-assessment"
    Framework = "SOC2"
  }
}

# PCI-DSS v3.2.1 Assessment
resource "aws_auditmanager_assessment" "pci_dss" {
  count = var.environment == "prod" ? 1 : 0

  depends_on = [aws_auditmanager_account_registration.main]

  name        = "${var.project_name}-${var.environment}-pci-assessment"
  description = "PCI DSS v3.2.1 compliance assessment"

  framework_id = data.aws_auditmanager_framework.pci_dss.id

  assessment_reports_destination {
    destination      = "s3://${aws_s3_bucket.audit_reports[0].id}/pci-dss/"
    destination_type = "S3"
  }

  scope {
    aws_accounts {
      id = data.aws_caller_identity.current.account_id
    }

    aws_services {
      service_name = "ec2"
    }
    aws_services {
      service_name = "s3"
    }
    aws_services {
      service_name = "rds"
    }
    aws_services {
      service_name = "iam"
    }
    aws_services {
      service_name = "kms"
    }
    aws_services {
      service_name = "cloudtrail"
    }
    aws_services {
      service_name = "wafv2"
    }
    aws_services {
      service_name = "elasticloadbalancing"
    }
    aws_services {
      service_name = "elasticache"
    }
  }

  roles {
    role_arn  = aws_iam_role.audit_manager.arn
    role_type = "PROCESS_OWNER"
  }

  tags = {
    Name      = "${var.project_name}-${var.environment}-pci-assessment"
    Framework = "PCI-DSS"
  }
}

# CIS AWS Foundations Benchmark Assessment
resource "aws_auditmanager_assessment" "cis" {
  count = var.environment == "prod" ? 1 : 0

  depends_on = [aws_auditmanager_account_registration.main]

  name        = "${var.project_name}-${var.environment}-cis-assessment"
  description = "CIS AWS Foundations Benchmark compliance assessment"

  framework_id = data.aws_auditmanager_framework.cis.id

  assessment_reports_destination {
    destination      = "s3://${aws_s3_bucket.audit_reports[0].id}/cis/"
    destination_type = "S3"
  }

  scope {
    aws_accounts {
      id = data.aws_caller_identity.current.account_id
    }

    aws_services {
      service_name = "iam"
    }
    aws_services {
      service_name = "cloudtrail"
    }
    aws_services {
      service_name = "config"
    }
    aws_services {
      service_name = "ec2"
    }
    aws_services {
      service_name = "s3"
    }
    aws_services {
      service_name = "kms"
    }
    aws_services {
      service_name = "rds"
    }
    aws_services {
      service_name = "sns"
    }
  }

  roles {
    role_arn  = aws_iam_role.audit_manager.arn
    role_type = "PROCESS_OWNER"
  }

  tags = {
    Name      = "${var.project_name}-${var.environment}-cis-assessment"
    Framework = "CIS"
  }
}

# NIST Cybersecurity Framework Assessment
resource "aws_auditmanager_assessment" "nist_csf" {
  count = var.environment == "prod" ? 1 : 0

  depends_on = [aws_auditmanager_account_registration.main]

  name        = "${var.project_name}-${var.environment}-nist-csf-assessment"
  description = "NIST Cybersecurity Framework compliance assessment"

  framework_id = data.aws_auditmanager_framework.nist_csf.id

  assessment_reports_destination {
    destination      = "s3://${aws_s3_bucket.audit_reports[0].id}/nist-csf/"
    destination_type = "S3"
  }

  scope {
    aws_accounts {
      id = data.aws_caller_identity.current.account_id
    }

    aws_services {
      service_name = "ec2"
    }
    aws_services {
      service_name = "s3"
    }
    aws_services {
      service_name = "rds"
    }
    aws_services {
      service_name = "iam"
    }
    aws_services {
      service_name = "kms"
    }
    aws_services {
      service_name = "cloudtrail"
    }
    aws_services {
      service_name = "config"
    }
    aws_services {
      service_name = "guardduty"
    }
    aws_services {
      service_name = "securityhub"
    }
    aws_services {
      service_name = "backup"
    }
  }

  roles {
    role_arn  = aws_iam_role.audit_manager.arn
    role_type = "PROCESS_OWNER"
  }

  tags = {
    Name      = "${var.project_name}-${var.environment}-nist-csf-assessment"
    Framework = "NIST-CSF"
  }
}

# Data sources for AWS-managed frameworks
data "aws_auditmanager_framework" "soc2" {
  name           = "Service Organization Control 2 (SOC 2)"
  framework_type = "Standard"
}

data "aws_auditmanager_framework" "pci_dss" {
  name           = "PCI DSS v3.2.1"
  framework_type = "Standard"
}

data "aws_auditmanager_framework" "cis" {
  name           = "CIS AWS Foundations Benchmark v1.4, Level 1 and 2"
  framework_type = "Standard"
}

data "aws_auditmanager_framework" "nist_csf" {
  name           = "NIST Cybersecurity Framework (CSF) v1.1"
  framework_type = "Standard"
}

# Audit Manager IAM Role
resource "aws_iam_role" "audit_manager" {
  name = "${var.project_name}-${var.environment}-audit-manager-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "auditmanager.amazonaws.com"
      }
    }]
  })

  tags = {
    Name = "${var.project_name}-${var.environment}-audit-manager-role"
  }
}

resource "aws_iam_role_policy_attachment" "audit_manager" {
  role       = aws_iam_role.audit_manager.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSAuditManagerServiceRolePolicy"
}

resource "aws_iam_role_policy" "audit_manager_s3" {
  name = "${var.project_name}-${var.environment}-audit-manager-s3"
  role = aws_iam_role.audit_manager.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "s3:PutObject",
        "s3:GetObject",
        "s3:ListBucket"
      ]
      Resource = var.environment == "prod" ? [
        aws_s3_bucket.audit_reports[0].arn,
        "${aws_s3_bucket.audit_reports[0].arn}/*"
      ] : ["arn:aws:s3:::placeholder"]
    }]
  })
}

# S3 Bucket for Audit Reports
resource "aws_s3_bucket" "audit_reports" {
  count  = var.environment == "prod" ? 1 : 0
  bucket = "${var.project_name}-${var.environment}-audit-reports-${data.aws_caller_identity.current.account_id}"

  tags = {
    Name               = "${var.project_name}-${var.environment}-audit-reports"
    DataClassification = "Confidential"
    Framework          = "SOC2,PCI-DSS,CIS,NIST"
  }
}

resource "aws_s3_bucket_versioning" "audit_reports" {
  count  = var.environment == "prod" ? 1 : 0
  bucket = aws_s3_bucket.audit_reports[0].id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "audit_reports" {
  count  = var.environment == "prod" ? 1 : 0
  bucket = aws_s3_bucket.audit_reports[0].id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.main.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "audit_reports" {
  count  = var.environment == "prod" ? 1 : 0
  bucket = aws_s3_bucket.audit_reports[0].id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "audit_reports" {
  count  = var.environment == "prod" ? 1 : 0
  bucket = aws_s3_bucket.audit_reports[0].id

  rule {
    id     = "archive-old-reports"
    status = "Enabled"

    transition {
      days          = 90
      storage_class = "STANDARD_IA"
    }

    transition {
      days          = 365
      storage_class = "GLACIER"
    }

    expiration {
      days = 2555
    }
  }
}

# -----------------------------------------------------------------------------
# AWS Config Conformance Packs — Pre-built Compliance Rule Sets
# -----------------------------------------------------------------------------

# Operational Best Practices for CIS AWS Foundations Benchmark
resource "aws_config_conformance_pack" "cis_benchmark" {
  name = "${var.project_name}-${var.environment}-cis-benchmark"

  template_body = <<-EOT
    Resources:
      CloudTrailEnabled:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: cloudtrail-enabled
          Source:
            Owner: AWS
            SourceIdentifier: CLOUD_TRAIL_ENABLED
      
      CloudTrailEncryptionEnabled:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: cloudtrail-encryption-enabled
          Source:
            Owner: AWS
            SourceIdentifier: CLOUD_TRAIL_ENCRYPTION_ENABLED
      
      CloudTrailLogFileValidation:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: cloudtrail-log-file-validation
          Source:
            Owner: AWS
            SourceIdentifier: CLOUD_TRAIL_LOG_FILE_VALIDATION_ENABLED
      
      IAMPasswordPolicy:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: iam-password-policy
          Source:
            Owner: AWS
            SourceIdentifier: IAM_PASSWORD_POLICY
      
      IAMRootAccessKeyCheck:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: iam-root-access-key-check
          Source:
            Owner: AWS
            SourceIdentifier: IAM_ROOT_ACCESS_KEY_CHECK
      
      MfaEnabledForIamConsoleAccess:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: mfa-enabled-for-iam-console-access
          Source:
            Owner: AWS
            SourceIdentifier: MFA_ENABLED_FOR_IAM_CONSOLE_ACCESS
      
      RootAccountMfaEnabled:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: root-account-mfa-enabled
          Source:
            Owner: AWS
            SourceIdentifier: ROOT_ACCOUNT_MFA_ENABLED
      
      VpcFlowLogsEnabled:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: vpc-flow-logs-enabled
          Source:
            Owner: AWS
            SourceIdentifier: VPC_FLOW_LOGS_ENABLED
      
      VpcDefaultSecurityGroupClosed:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: vpc-default-security-group-closed
          Source:
            Owner: AWS
            SourceIdentifier: VPC_DEFAULT_SECURITY_GROUP_CLOSED
      
      S3BucketPublicReadProhibited:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: s3-bucket-public-read-prohibited
          Source:
            Owner: AWS
            SourceIdentifier: S3_BUCKET_PUBLIC_READ_PROHIBITED
      
      S3BucketPublicWriteProhibited:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: s3-bucket-public-write-prohibited
          Source:
            Owner: AWS
            SourceIdentifier: S3_BUCKET_PUBLIC_WRITE_PROHIBITED
      
      S3BucketServerSideEncryptionEnabled:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: s3-bucket-server-side-encryption-enabled
          Source:
            Owner: AWS
            SourceIdentifier: S3_BUCKET_SERVER_SIDE_ENCRYPTION_ENABLED
      
      S3BucketSslRequestsOnly:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: s3-bucket-ssl-requests-only
          Source:
            Owner: AWS
            SourceIdentifier: S3_BUCKET_SSL_REQUESTS_ONLY
      
      EbsEncryptionByDefault:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: ebs-encryption-by-default
          Source:
            Owner: AWS
            SourceIdentifier: EC2_EBS_ENCRYPTION_BY_DEFAULT
      
      RdsEncryptionEnabled:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: rds-storage-encrypted
          Source:
            Owner: AWS
            SourceIdentifier: RDS_STORAGE_ENCRYPTED
      
      KmsKeyRotationEnabled:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: kms-cmk-key-rotation-enabled
          Source:
            Owner: AWS
            SourceIdentifier: CMK_BACKING_KEY_ROTATION_ENABLED
  EOT

  depends_on = [aws_config_configuration_recorder_status.main]

  tags = {
    Name      = "${var.project_name}-${var.environment}-cis-conformance"
    Framework = "CIS"
  }
}

# Operational Best Practices for PCI DSS
resource "aws_config_conformance_pack" "pci_dss" {
  count = var.environment == "prod" ? 1 : 0
  name  = "${var.project_name}-${var.environment}-pci-dss"

  template_body = <<-EOT
    Resources:
      AlbHttpToHttpsRedirection:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: alb-http-to-https-redirection-check
          Source:
            Owner: AWS
            SourceIdentifier: ALB_HTTP_TO_HTTPS_REDIRECTION_CHECK
      
      AlbWafEnabled:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: alb-waf-enabled
          Source:
            Owner: AWS
            SourceIdentifier: ALB_WAF_ENABLED
      
      CloudTrailCloudWatchLogsEnabled:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: cloudtrail-cloudwatch-logs-enabled
          Source:
            Owner: AWS
            SourceIdentifier: CLOUD_TRAIL_CLOUD_WATCH_LOGS_ENABLED
      
      Ec2InstanceManagedBySsm:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: ec2-instance-managed-by-ssm
          Source:
            Owner: AWS
            SourceIdentifier: EC2_INSTANCE_MANAGED_BY_SSM
      
      Ec2InstanceNoPublicIp:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: ec2-instance-no-public-ip
          Source:
            Owner: AWS
            SourceIdentifier: EC2_INSTANCE_NO_PUBLIC_IP
      
      ElasticacheRedisClusterAutomaticBackupCheck:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: elasticache-redis-cluster-automatic-backup-check
          Source:
            Owner: AWS
            SourceIdentifier: ELASTICACHE_REDIS_CLUSTER_AUTOMATIC_BACKUP_CHECK
      
      GuarddutynEnabledCentralized:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: guardduty-enabled-centralized
          Source:
            Owner: AWS
            SourceIdentifier: GUARDDUTY_ENABLED_CENTRALIZED
      
      IamPolicyNoStatementsWithAdminAccess:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: iam-policy-no-statements-with-admin-access
          Source:
            Owner: AWS
            SourceIdentifier: IAM_POLICY_NO_STATEMENTS_WITH_ADMIN_ACCESS
      
      IamUserNoPoliciesCheck:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: iam-user-no-policies-check
          Source:
            Owner: AWS
            SourceIdentifier: IAM_USER_NO_POLICIES_CHECK
      
      RdsInstancePublicAccessCheck:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: rds-instance-public-access-check
          Source:
            Owner: AWS
            SourceIdentifier: RDS_INSTANCE_PUBLIC_ACCESS_CHECK
      
      RdsMultiAzSupport:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: rds-multi-az-support
          Source:
            Owner: AWS
            SourceIdentifier: RDS_MULTI_AZ_SUPPORT
      
      RedshiftClusterEncryptionAtRest:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: secretsmanager-rotation-enabled-check
          Source:
            Owner: AWS
            SourceIdentifier: SECRETSMANAGER_ROTATION_ENABLED_CHECK
      
      SecurityhubEnabled:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: securityhub-enabled
          Source:
            Owner: AWS
            SourceIdentifier: SECURITYHUB_ENABLED
      
      SnsEncryptedKms:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: sns-encrypted-kms
          Source:
            Owner: AWS
            SourceIdentifier: SNS_ENCRYPTED_KMS
      
      WafGlobalWebAclNotEmpty:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: waf-global-webacl-not-empty
          Source:
            Owner: AWS
            SourceIdentifier: WAF_GLOBAL_WEBACL_NOT_EMPTY
  EOT

  depends_on = [aws_config_configuration_recorder_status.main]

  tags = {
    Name      = "${var.project_name}-${var.environment}-pci-conformance"
    Framework = "PCI-DSS"
  }
}

# Security Best Practices Conformance Pack
resource "aws_config_conformance_pack" "security_best_practices" {
  name = "${var.project_name}-${var.environment}-security-best-practices"

  template_body = <<-EOT
    Resources:
      AccessKeysRotated:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: access-keys-rotated
          Source:
            Owner: AWS
            SourceIdentifier: ACCESS_KEYS_ROTATED
          InputParameters:
            maxAccessKeyAge: "90"
      
      AcmCertificateExpirationCheck:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: acm-certificate-expiration-check
          Source:
            Owner: AWS
            SourceIdentifier: ACM_CERTIFICATE_EXPIRATION_CHECK
          InputParameters:
            daysToExpiration: "30"
      
      AutoScalingGroupElbHealthcheckRequired:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: autoscaling-group-elb-healthcheck-required
          Source:
            Owner: AWS
            SourceIdentifier: AUTOSCALING_GROUP_ELB_HEALTHCHECK_REQUIRED
      
      CloudwatchAlarmActionCheck:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: cloudwatch-alarm-action-check
          Source:
            Owner: AWS
            SourceIdentifier: CLOUDWATCH_ALARM_ACTION_CHECK
          InputParameters:
            alarmActionRequired: "true"
      
      Ec2Imdsv2Check:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: ec2-imdsv2-check
          Source:
            Owner: AWS
            SourceIdentifier: EC2_IMDSV2_CHECK
      
      ElbLoggingEnabled:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: elb-logging-enabled
          Source:
            Owner: AWS
            SourceIdentifier: ELB_LOGGING_ENABLED
      
      IncomingSshDisabled:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: incoming-ssh-disabled
          Source:
            Owner: AWS
            SourceIdentifier: INCOMING_SSH_DISABLED
      
      RestrictedIncomingTraffic:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: restricted-common-ports
          Source:
            Owner: AWS
            SourceIdentifier: RESTRICTED_INCOMING_TRAFFIC
          InputParameters:
            blockedPort1: "20"
            blockedPort2: "21"
            blockedPort3: "3389"
            blockedPort4: "3306"
            blockedPort5: "4333"
      
      SecretsmanagerScheduledRotationSuccessCheck:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: secretsmanager-scheduled-rotation-success-check
          Source:
            Owner: AWS
            SourceIdentifier: SECRETSMANAGER_SCHEDULED_ROTATION_SUCCESS_CHECK
      
      SecretsmanagerUsingCmk:
        Type: AWS::Config::ConfigRule
        Properties:
          ConfigRuleName: secretsmanager-using-cmk
          Source:
            Owner: AWS
            SourceIdentifier: SECRETSMANAGER_USING_CMK
  EOT

  depends_on = [aws_config_configuration_recorder_status.main]

  tags = {
    Name      = "${var.project_name}-${var.environment}-security-conformance"
    Framework = "AWS-Security-Best-Practices"
  }
}

# -----------------------------------------------------------------------------
# Compliance Dashboard CloudWatch Metrics
# -----------------------------------------------------------------------------

resource "aws_cloudwatch_dashboard" "compliance" {
  count          = var.environment == "prod" ? 1 : 0
  dashboard_name = "${var.project_name}-${var.environment}-compliance"

  dashboard_body = jsonencode({
    widgets = [
      {
        type   = "text"
        x      = 0
        y      = 0
        width  = 24
        height = 1
        properties = {
          markdown = "# Compliance Dashboard - ${var.project_name} ${upper(var.environment)}\n**Framework Coverage:** CIS | PCI-DSS | SOC 2 | NIST CSF | ISO 27001"
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 1
        width  = 8
        height = 6
        properties = {
          title  = "Config Rule Compliance"
          region = var.aws_region
          metrics = [
            ["AWS/Config", "ComplianceByConfigRuleCount", { stat = "Average", label = "Compliant Rules" }]
          ]
          period = 3600
          view   = "singleValue"
        }
      },
      {
        type   = "metric"
        x      = 8
        y      = 1
        width  = 8
        height = 6
        properties = {
          title  = "Security Hub Findings"
          region = var.aws_region
          metrics = [
            ["AWS/SecurityHub", "SecurityHubFindingCount", "FindingSeverity", "CRITICAL", { stat = "Sum", label = "Critical" }],
            ["...", "HIGH", { stat = "Sum", label = "High" }],
            ["...", "MEDIUM", { stat = "Sum", label = "Medium" }]
          ]
          period = 3600
          view   = "timeSeries"
        }
      },
      {
        type   = "metric"
        x      = 16
        y      = 1
        width  = 8
        height = 6
        properties = {
          title  = "Inspector Findings"
          region = var.aws_region
          metrics = [
            ["AWS/Inspector", "VulnerabilityCount", "Severity", "CRITICAL", { stat = "Sum", label = "Critical" }],
            ["...", "HIGH", { stat = "Sum", label = "High" }]
          ]
          period = 3600
          view   = "timeSeries"
        }
      }
    ]
  })
}
