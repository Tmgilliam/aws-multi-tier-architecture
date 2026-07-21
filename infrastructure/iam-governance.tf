# IAM Governance — Access Analyzer, Permission Boundaries, Advanced Controls
# NIST CSF: PR.AC (Access Control), ID.AM (Asset Management)
# CIS AWS Foundations: 1.1-1.22 (IAM Controls)
# PCI-DSS: 7.1-7.2 (Access Control), 8.1-8.3 (Identification & Authentication)
# ISO 27001: A.9 (Access Control)
# SOC 2: CC6.1-6.3 (Logical & Physical Access Controls)

# -----------------------------------------------------------------------------
# IAM Access Analyzer — Identify Unintended Resource Access
# Azure equivalent: Azure AD Access Reviews, Entra Permissions Management
# -----------------------------------------------------------------------------

resource "aws_accessanalyzer_analyzer" "account" {
  analyzer_name = "${var.project_name}-${var.environment}-access-analyzer"
  type          = "ACCOUNT"

  tags = {
    Name      = "${var.project_name}-${var.environment}-access-analyzer"
    Framework = "CIS-1.20,NIST-PR.AC,ISO-A.9.2"
  }
}

# Archive rule for known external access patterns
resource "aws_accessanalyzer_archive_rule" "trusted_accounts" {
  analyzer_name = aws_accessanalyzer_analyzer.account.analyzer_name
  rule_name     = "trusted-aws-services"

  filter {
    criteria = "principal.AWS"
    contains = [
      "cloudtrail.amazonaws.com",
      "config.amazonaws.com",
      "guardduty.amazonaws.com"
    ]
  }
}

# EventBridge rule for Access Analyzer findings
resource "aws_cloudwatch_event_rule" "access_analyzer_findings" {
  name        = "${var.project_name}-${var.environment}-access-analyzer-findings"
  description = "Capture IAM Access Analyzer findings for external access"

  event_pattern = jsonencode({
    source      = ["aws.access-analyzer"]
    detail-type = ["Access Analyzer Finding"]
    detail = {
      status = ["ACTIVE"]
    }
  })

  tags = {
    Name      = "${var.project_name}-${var.environment}-access-analyzer-events"
    Framework = "CIS-1.20,NIST-PR.AC"
  }
}

resource "aws_cloudwatch_event_target" "access_analyzer_to_sns" {
  rule      = aws_cloudwatch_event_rule.access_analyzer_findings.name
  target_id = "SendToSNS"
  arn       = aws_sns_topic.security_alerts.arn

  input_transformer {
    input_paths = {
      resourceType = "$.detail.resourceType"
      resource     = "$.detail.resource"
      principal    = "$.detail.principal"
      action       = "$.detail.action"
    }
    input_template = "\"Access Analyzer Finding: <resourceType> '<resource>' allows access from external principal '<principal>' for action '<action>'\""
  }
}

# -----------------------------------------------------------------------------
# IAM Access Analyzer — Unused Access Analysis
# Identifies unused permissions, roles, and access keys
# -----------------------------------------------------------------------------

resource "aws_accessanalyzer_analyzer" "unused_access" {
  analyzer_name = "${var.project_name}-${var.environment}-unused-access-analyzer"
  type          = "ACCOUNT_UNUSED_ACCESS"

  configuration {
    unused_access {
      unused_access_age = 90
    }
  }

  tags = {
    Name      = "${var.project_name}-${var.environment}-unused-access-analyzer"
    Framework = "CIS-1.12,NIST-PR.AC,ISO-A.9.2.5"
  }
}

# -----------------------------------------------------------------------------
# Permission Boundary — Prevent Privilege Escalation
# NIST CSF: PR.AC-4 (Least Privilege)
# ISO 27001: A.9.2.3 (Management of privileged access rights)
# -----------------------------------------------------------------------------

resource "aws_iam_policy" "permission_boundary" {
  name        = "${var.project_name}-${var.environment}-permission-boundary"
  description = "Permission boundary preventing privilege escalation"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowEC2AndRelatedServices"
        Effect = "Allow"
        Action = [
          "ec2:*",
          "elasticloadbalancing:*",
          "autoscaling:*",
          "cloudwatch:*",
          "logs:*",
          "s3:*",
          "rds:*",
          "elasticache:*",
          "secretsmanager:GetSecretValue",
          "secretsmanager:DescribeSecret",
          "kms:Decrypt",
          "kms:GenerateDataKey*",
          "ssm:GetParameter*",
          "ssm:DescribeInstanceInformation",
          "ssm:SendCommand",
          "ssm:ListCommands",
          "ssm:ListCommandInvocations"
        ]
        Resource = "*"
        Condition = {
          StringEquals = {
            "aws:RequestedRegion" = [var.aws_region, var.dr_region]
          }
        }
      },
      {
        Sid    = "DenyIAMEscalation"
        Effect = "Deny"
        Action = [
          "iam:CreateUser",
          "iam:CreateRole",
          "iam:CreatePolicy",
          "iam:AttachUserPolicy",
          "iam:AttachRolePolicy",
          "iam:PutUserPolicy",
          "iam:PutRolePolicy",
          "iam:DeleteRolePermissionsBoundary",
          "iam:DeleteUserPermissionsBoundary",
          "iam:SetDefaultPolicyVersion",
          "iam:UpdateAssumeRolePolicy"
        ]
        Resource = "*"
      },
      {
        Sid    = "DenyOrganizationChanges"
        Effect = "Deny"
        Action = [
          "organizations:*",
          "account:*"
        ]
        Resource = "*"
      },
      {
        Sid    = "DenySecurityServiceDisable"
        Effect = "Deny"
        Action = [
          "guardduty:DeleteDetector",
          "guardduty:DisassociateFromMasterAccount",
          "guardduty:StopMonitoringMembers",
          "securityhub:DisableSecurityHub",
          "config:DeleteConfigurationRecorder",
          "config:StopConfigurationRecorder",
          "cloudtrail:DeleteTrail",
          "cloudtrail:StopLogging",
          "inspector2:Disable"
        ]
        Resource = "*"
      },
      {
        Sid    = "DenyVPCFlowLogDeletion"
        Effect = "Deny"
        Action = [
          "ec2:DeleteFlowLogs",
          "logs:DeleteLogGroup"
        ]
        Resource = "*"
        Condition = {
          StringLike = {
            "aws:ResourceTag/Purpose" = ["audit-logs", "flow-logs", "security"]
          }
        }
      }
    ]
  })

  tags = {
    Name      = "${var.project_name}-${var.environment}-permission-boundary"
    Framework = "NIST-PR.AC-4,ISO-A.9.2.3,PCI-7.1"
  }
}

# Apply permission boundary to application role
resource "aws_iam_role_policy_attachment" "app_permission_boundary" {
  role       = aws_iam_role.app.name
  policy_arn = aws_iam_policy.permission_boundary.arn
}

# -----------------------------------------------------------------------------
# IAM Password Policy — Account Level
# CIS AWS Foundations: 1.5-1.11 (Password Policy)
# NIST: PR.AC-1 (Authentication)
# PCI-DSS: 8.2.3-8.2.5 (Password requirements)
# -----------------------------------------------------------------------------

resource "aws_iam_account_password_policy" "strict" {
  minimum_password_length        = 14
  require_lowercase_characters   = true
  require_uppercase_characters   = true
  require_numbers                = true
  require_symbols                = true
  allow_users_to_change_password = true
  max_password_age               = 90
  password_reuse_prevention      = 24
  hard_expiry                    = false
}

# -----------------------------------------------------------------------------
# Service-Linked Roles for Security Services
# Ensures security services can operate properly
# -----------------------------------------------------------------------------

# Note: These are created automatically by AWS when the service is enabled,
# but documenting here for completeness and to ensure they exist

# -----------------------------------------------------------------------------
# IAM Policy for Application Secrets Access
# Least privilege access to secrets
# -----------------------------------------------------------------------------

resource "aws_iam_policy" "app_secrets_access" {
  name        = "${var.project_name}-${var.environment}-secrets-access"
  description = "Least privilege access to application secrets"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "GetSecrets"
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue",
          "secretsmanager:DescribeSecret"
        ]
        Resource = [
          aws_secretsmanager_secret.db_credentials.arn,
          aws_secretsmanager_secret.redis_auth.arn
        ]
      },
      {
        Sid    = "DecryptSecrets"
        Effect = "Allow"
        Action = [
          "kms:Decrypt"
        ]
        Resource = aws_kms_key.main.arn
        Condition = {
          StringEquals = {
            "kms:ViaService" = "secretsmanager.${var.aws_region}.amazonaws.com"
          }
        }
      }
    ]
  })

  tags = {
    Name      = "${var.project_name}-${var.environment}-secrets-policy"
    Framework = "NIST-PR.AC-4,ISO-A.9.4.1"
  }
}

resource "aws_iam_role_policy_attachment" "app_secrets" {
  role       = aws_iam_role.app.name
  policy_arn = aws_iam_policy.app_secrets_access.arn
}

# -----------------------------------------------------------------------------
# CloudWatch Alarms for IAM Events
# CIS AWS Foundations: 3.1-3.14 (Monitoring)
# -----------------------------------------------------------------------------

# Console login without MFA
resource "aws_cloudwatch_log_metric_filter" "console_login_without_mfa" {
  name           = "${var.project_name}-${var.environment}-console-login-no-mfa"
  log_group_name = aws_cloudwatch_log_group.cloudtrail.name
  pattern        = "{ ($.eventName = \"ConsoleLogin\") && ($.additionalEventData.MFAUsed != \"Yes\") }"

  metric_transformation {
    name      = "ConsoleLoginWithoutMFA"
    namespace = "${var.project_name}/Security"
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "console_login_without_mfa" {
  alarm_name          = "${var.project_name}-${var.environment}-console-login-no-mfa"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 1
  metric_name         = "ConsoleLoginWithoutMFA"
  namespace           = "${var.project_name}/Security"
  period              = 300
  statistic           = "Sum"
  threshold           = 1
  alarm_description   = "SECURITY: Console login without MFA detected"
  alarm_actions       = [aws_sns_topic.security_alerts.arn]

  tags = {
    Name      = "${var.project_name}-${var.environment}-no-mfa-alarm"
    Framework = "CIS-3.2,NIST-PR.AC,PCI-8.3"
  }
}

# Failed console logins
resource "aws_cloudwatch_log_metric_filter" "failed_console_logins" {
  name           = "${var.project_name}-${var.environment}-failed-console-logins"
  log_group_name = aws_cloudwatch_log_group.cloudtrail.name
  pattern        = "{ ($.eventName = ConsoleLogin) && ($.errorMessage = \"Failed authentication\") }"

  metric_transformation {
    name      = "FailedConsoleLogins"
    namespace = "${var.project_name}/Security"
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "failed_console_logins" {
  alarm_name          = "${var.project_name}-${var.environment}-failed-console-logins"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 1
  metric_name         = "FailedConsoleLogins"
  namespace           = "${var.project_name}/Security"
  period              = 300
  statistic           = "Sum"
  threshold           = 5
  alarm_description   = "SECURITY: Multiple failed console login attempts"
  alarm_actions       = [aws_sns_topic.security_alerts.arn]

  tags = {
    Name      = "${var.project_name}-${var.environment}-failed-logins-alarm"
    Framework = "CIS-3.6,NIST-DE.CM,PCI-10.2.4"
  }
}

# CMK disable or scheduled deletion
resource "aws_cloudwatch_log_metric_filter" "cmk_changes" {
  name           = "${var.project_name}-${var.environment}-cmk-changes"
  log_group_name = aws_cloudwatch_log_group.cloudtrail.name
  pattern        = "{ ($.eventSource = kms.amazonaws.com) && (($.eventName = DisableKey) || ($.eventName = ScheduleKeyDeletion)) }"

  metric_transformation {
    name      = "CMKChanges"
    namespace = "${var.project_name}/Security"
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "cmk_changes" {
  alarm_name          = "${var.project_name}-${var.environment}-cmk-changes"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 1
  metric_name         = "CMKChanges"
  namespace           = "${var.project_name}/Security"
  period              = 300
  statistic           = "Sum"
  threshold           = 1
  alarm_description   = "CRITICAL: KMS CMK disabled or scheduled for deletion"
  alarm_actions       = [aws_sns_topic.security_alerts.arn]

  tags = {
    Name      = "${var.project_name}-${var.environment}-cmk-alarm"
    Framework = "CIS-3.7,NIST-PR.DS,PCI-3.5"
  }
}

# S3 bucket policy changes
resource "aws_cloudwatch_log_metric_filter" "s3_policy_changes" {
  name           = "${var.project_name}-${var.environment}-s3-policy-changes"
  log_group_name = aws_cloudwatch_log_group.cloudtrail.name
  pattern        = "{ ($.eventSource = s3.amazonaws.com) && (($.eventName = PutBucketAcl) || ($.eventName = PutBucketPolicy) || ($.eventName = PutBucketCors) || ($.eventName = PutBucketLifecycle) || ($.eventName = PutBucketReplication) || ($.eventName = DeleteBucketPolicy) || ($.eventName = DeleteBucketCors) || ($.eventName = DeleteBucketLifecycle) || ($.eventName = DeleteBucketReplication)) }"

  metric_transformation {
    name      = "S3PolicyChanges"
    namespace = "${var.project_name}/Security"
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "s3_policy_changes" {
  alarm_name          = "${var.project_name}-${var.environment}-s3-policy-changes"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 1
  metric_name         = "S3PolicyChanges"
  namespace           = "${var.project_name}/Security"
  period              = 300
  statistic           = "Sum"
  threshold           = 1
  alarm_description   = "WARNING: S3 bucket policy changes detected"
  alarm_actions       = [aws_sns_topic.security_alerts.arn]

  tags = {
    Name      = "${var.project_name}-${var.environment}-s3-policy-alarm"
    Framework = "CIS-3.8,NIST-PR.DS,ISO-A.8.2"
  }
}

# Network ACL changes
resource "aws_cloudwatch_log_metric_filter" "nacl_changes" {
  name           = "${var.project_name}-${var.environment}-nacl-changes"
  log_group_name = aws_cloudwatch_log_group.cloudtrail.name
  pattern        = "{ ($.eventName = CreateNetworkAcl) || ($.eventName = CreateNetworkAclEntry) || ($.eventName = DeleteNetworkAcl) || ($.eventName = DeleteNetworkAclEntry) || ($.eventName = ReplaceNetworkAclEntry) || ($.eventName = ReplaceNetworkAclAssociation) }"

  metric_transformation {
    name      = "NACLChanges"
    namespace = "${var.project_name}/Security"
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "nacl_changes" {
  alarm_name          = "${var.project_name}-${var.environment}-nacl-changes"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 1
  metric_name         = "NACLChanges"
  namespace           = "${var.project_name}/Security"
  period              = 300
  statistic           = "Sum"
  threshold           = 1
  alarm_description   = "WARNING: Network ACL changes detected"
  alarm_actions       = [aws_sns_topic.security_alerts.arn]

  tags = {
    Name      = "${var.project_name}-${var.environment}-nacl-alarm"
    Framework = "CIS-3.11,NIST-PR.AC,PCI-1.2"
  }
}

# Network Gateway changes
resource "aws_cloudwatch_log_metric_filter" "gateway_changes" {
  name           = "${var.project_name}-${var.environment}-gateway-changes"
  log_group_name = aws_cloudwatch_log_group.cloudtrail.name
  pattern        = "{ ($.eventName = CreateCustomerGateway) || ($.eventName = DeleteCustomerGateway) || ($.eventName = AttachInternetGateway) || ($.eventName = CreateInternetGateway) || ($.eventName = DeleteInternetGateway) || ($.eventName = DetachInternetGateway) }"

  metric_transformation {
    name      = "GatewayChanges"
    namespace = "${var.project_name}/Security"
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "gateway_changes" {
  alarm_name          = "${var.project_name}-${var.environment}-gateway-changes"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 1
  metric_name         = "GatewayChanges"
  namespace           = "${var.project_name}/Security"
  period              = 300
  statistic           = "Sum"
  threshold           = 1
  alarm_description   = "WARNING: Network gateway changes detected"
  alarm_actions       = [aws_sns_topic.security_alerts.arn]

  tags = {
    Name      = "${var.project_name}-${var.environment}-gateway-alarm"
    Framework = "CIS-3.12,NIST-PR.AC,PCI-1.2"
  }
}

# Route table changes
resource "aws_cloudwatch_log_metric_filter" "route_table_changes" {
  name           = "${var.project_name}-${var.environment}-route-table-changes"
  log_group_name = aws_cloudwatch_log_group.cloudtrail.name
  pattern        = "{ ($.eventName = CreateRoute) || ($.eventName = CreateRouteTable) || ($.eventName = ReplaceRoute) || ($.eventName = ReplaceRouteTableAssociation) || ($.eventName = DeleteRouteTable) || ($.eventName = DeleteRoute) || ($.eventName = DisassociateRouteTable) }"

  metric_transformation {
    name      = "RouteTableChanges"
    namespace = "${var.project_name}/Security"
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "route_table_changes" {
  alarm_name          = "${var.project_name}-${var.environment}-route-table-changes"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 1
  metric_name         = "RouteTableChanges"
  namespace           = "${var.project_name}/Security"
  period              = 300
  statistic           = "Sum"
  threshold           = 1
  alarm_description   = "WARNING: Route table changes detected"
  alarm_actions       = [aws_sns_topic.security_alerts.arn]

  tags = {
    Name      = "${var.project_name}-${var.environment}-route-table-alarm"
    Framework = "CIS-3.13,NIST-PR.AC,PCI-1.2"
  }
}

# VPC changes
resource "aws_cloudwatch_log_metric_filter" "vpc_changes" {
  name           = "${var.project_name}-${var.environment}-vpc-changes"
  log_group_name = aws_cloudwatch_log_group.cloudtrail.name
  pattern        = "{ ($.eventName = CreateVpc) || ($.eventName = DeleteVpc) || ($.eventName = ModifyVpcAttribute) || ($.eventName = AcceptVpcPeeringConnection) || ($.eventName = CreateVpcPeeringConnection) || ($.eventName = DeleteVpcPeeringConnection) || ($.eventName = RejectVpcPeeringConnection) || ($.eventName = AttachClassicLinkVpc) || ($.eventName = DetachClassicLinkVpc) || ($.eventName = DisableVpcClassicLink) || ($.eventName = EnableVpcClassicLink) }"

  metric_transformation {
    name      = "VPCChanges"
    namespace = "${var.project_name}/Security"
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "vpc_changes" {
  alarm_name          = "${var.project_name}-${var.environment}-vpc-changes"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 1
  metric_name         = "VPCChanges"
  namespace           = "${var.project_name}/Security"
  period              = 300
  statistic           = "Sum"
  threshold           = 1
  alarm_description   = "WARNING: VPC changes detected"
  alarm_actions       = [aws_sns_topic.security_alerts.arn]

  tags = {
    Name      = "${var.project_name}-${var.environment}-vpc-alarm"
    Framework = "CIS-3.14,NIST-PR.AC,PCI-1.2"
  }
}
