# Automated Remediation — Auto-fix Security Findings
# NIST CSF: RS.RP (Response Planning), RS.MI (Mitigation)
# NIST CSF: PR.IP (Information Protection Processes)
# CIS AWS Foundations: Automation for compliance
# PCI-DSS: 12.10 (Incident response)
# ISO 27001: A.16.1 (Management of information security incidents)
# SOC 2: CC7.4 (Incident response), CC7.5 (Recovery)

# -----------------------------------------------------------------------------
# Auto-Remediation Lambda Function
# Azure equivalent: Azure Logic Apps, Azure Automation
# -----------------------------------------------------------------------------

resource "aws_lambda_function" "auto_remediation" {
  function_name = "${var.project_name}-${var.environment}-auto-remediation"
  role          = aws_iam_role.auto_remediation.arn
  handler       = "index.handler"
  runtime       = "python3.11"
  timeout       = 300
  memory_size   = 256

  filename         = data.archive_file.auto_remediation.output_path
  source_code_hash = data.archive_file.auto_remediation.output_base64sha256

  environment {
    variables = {
      ENVIRONMENT     = var.environment
      SNS_TOPIC_ARN   = aws_sns_topic.security_alerts.arn
      PROJECT_NAME    = var.project_name
      LOG_LEVEL       = var.environment == "prod" ? "INFO" : "DEBUG"
    }
  }

  tracing_config {
    mode = "Active"
  }

  tags = {
    Name      = "${var.project_name}-${var.environment}-auto-remediation"
    Framework = "NIST-RS.RP,PCI-12.10,ISO-A.16.1"
  }
}

data "archive_file" "auto_remediation" {
  type        = "zip"
  output_path = "${path.module}/lambda/auto_remediation.zip"

  source {
    content  = <<-EOF
import boto3
import json
import os
import logging

logger = logging.getLogger()
logger.setLevel(os.environ.get('LOG_LEVEL', 'INFO'))

ec2 = boto3.client('ec2')
s3 = boto3.client('s3')
sns = boto3.client('sns')
iam = boto3.client('iam')
securityhub = boto3.client('securityhub')

SNS_TOPIC_ARN = os.environ['SNS_TOPIC_ARN']
PROJECT_NAME = os.environ['PROJECT_NAME']
ENVIRONMENT = os.environ['ENVIRONMENT']

def handler(event, context):
    """
    Main handler for auto-remediation.
    Processes events from Config, Security Hub, and GuardDuty.
    """
    logger.info(f"Received event: {json.dumps(event)}")
    
    source = event.get('source', '')
    detail_type = event.get('detail-type', '')
    
    try:
        if source == 'aws.securityhub':
            return handle_security_hub_finding(event)
        elif source == 'aws.config':
            return handle_config_compliance(event)
        elif source == 'aws.guardduty':
            return handle_guardduty_finding(event)
        else:
            logger.warning(f"Unknown event source: {source}")
            return {'statusCode': 200, 'body': 'No action taken'}
    except Exception as e:
        logger.error(f"Error in auto-remediation: {str(e)}")
        notify_error(str(e), event)
        raise

def handle_security_hub_finding(event):
    """Handle Security Hub findings."""
    findings = event.get('detail', {}).get('findings', [])
    
    for finding in findings:
        finding_type = finding.get('Types', [''])[0]
        resource_type = finding.get('Resources', [{}])[0].get('Type', '')
        severity = finding.get('Severity', {}).get('Label', 'UNKNOWN')
        
        logger.info(f"Processing finding: {finding_type}, severity: {severity}")
        
        # S3 Public Access
        if 'S3' in finding_type and 'Public' in finding_type:
            remediate_s3_public_access(finding)
        
        # Unencrypted EBS
        elif 'EBS' in finding_type and 'Encrypt' in finding_type:
            notify_finding(finding, "EBS encryption requires manual remediation")
        
        # Security Group - unrestricted access
        elif 'SecurityGroup' in finding_type:
            remediate_security_group(finding)
        
        # IAM - unused credentials
        elif 'IAM' in finding_type and 'unused' in finding_type.lower():
            remediate_unused_credentials(finding)
        
        # Default - notify only
        else:
            notify_finding(finding, "Requires manual review")
    
    return {'statusCode': 200, 'body': f'Processed {len(findings)} findings'}

def handle_config_compliance(event):
    """Handle AWS Config compliance changes."""
    detail = event.get('detail', {})
    config_rule = detail.get('configRuleName', '')
    compliance = detail.get('newEvaluationResult', {}).get('complianceType', '')
    resource_id = detail.get('resourceId', '')
    
    if compliance == 'NON_COMPLIANT':
        logger.info(f"Non-compliant resource: {resource_id} for rule: {config_rule}")
        
        # S3 bucket SSL
        if 's3-ssl' in config_rule.lower():
            remediate_s3_ssl(resource_id)
        
        # S3 public access
        elif 's3-public' in config_rule.lower():
            remediate_s3_public_block(resource_id)
        
        # EBS default encryption
        elif 'ebs-encryption' in config_rule.lower():
            notify_compliance(config_rule, resource_id, "Enable EBS encryption by default")
        
        else:
            notify_compliance(config_rule, resource_id, "Requires manual remediation")
    
    return {'statusCode': 200, 'body': f'Processed config event for {config_rule}'}

def handle_guardduty_finding(event):
    """Handle GuardDuty findings."""
    detail = event.get('detail', {})
    finding_type = detail.get('type', '')
    severity = detail.get('severity', 0)
    
    logger.info(f"GuardDuty finding: {finding_type}, severity: {severity}")
    
    # High severity - immediate action
    if severity >= 7:
        resource = detail.get('resource', {})
        
        # Compromised EC2 instance
        if 'Instance' in finding_type:
            instance_id = resource.get('instanceDetails', {}).get('instanceId')
            if instance_id:
                isolate_ec2_instance(instance_id, finding_type)
        
        # Compromised IAM credentials
        elif 'IAMUser' in finding_type:
            access_key = resource.get('accessKeyDetails', {}).get('accessKeyId')
            user_name = resource.get('accessKeyDetails', {}).get('userName')
            if access_key and user_name:
                disable_access_key(user_name, access_key, finding_type)
    
    # Always notify for GuardDuty findings
    notify_guardduty(detail)
    
    return {'statusCode': 200, 'body': f'Processed GuardDuty finding: {finding_type}'}

def remediate_s3_public_access(finding):
    """Block public access on S3 bucket."""
    bucket_name = None
    for resource in finding.get('Resources', []):
        if resource.get('Type') == 'AwsS3Bucket':
            bucket_name = resource.get('Id', '').split(':')[-1]
            break
    
    if bucket_name:
        try:
            s3.put_public_access_block(
                Bucket=bucket_name,
                PublicAccessBlockConfiguration={
                    'BlockPublicAcls': True,
                    'IgnorePublicAcls': True,
                    'BlockPublicPolicy': True,
                    'RestrictPublicBuckets': True
                }
            )
            logger.info(f"Blocked public access on bucket: {bucket_name}")
            notify_remediation("S3 Public Access Blocked", bucket_name, "AUTOMATED")
            update_finding_status(finding, 'RESOLVED')
        except Exception as e:
            logger.error(f"Failed to remediate S3 bucket {bucket_name}: {str(e)}")
            notify_remediation("S3 Remediation Failed", bucket_name, str(e))

def remediate_s3_public_block(bucket_name):
    """Enable public access block on S3 bucket."""
    try:
        s3.put_public_access_block(
            Bucket=bucket_name,
            PublicAccessBlockConfiguration={
                'BlockPublicAcls': True,
                'IgnorePublicAcls': True,
                'BlockPublicPolicy': True,
                'RestrictPublicBuckets': True
            }
        )
        logger.info(f"Enabled public access block on: {bucket_name}")
        notify_remediation("S3 Public Block Enabled", bucket_name, "AUTOMATED")
    except Exception as e:
        logger.error(f"Failed to enable public block on {bucket_name}: {str(e)}")

def remediate_s3_ssl(bucket_name):
    """Add SSL-only bucket policy."""
    ssl_policy = {
        "Version": "2012-10-17",
        "Statement": [{
            "Sid": "DenyNonSSL",
            "Effect": "Deny",
            "Principal": "*",
            "Action": "s3:*",
            "Resource": [
                f"arn:aws:s3:::{bucket_name}",
                f"arn:aws:s3:::{bucket_name}/*"
            ],
            "Condition": {
                "Bool": {"aws:SecureTransport": "false"}
            }
        }]
    }
    
    try:
        # Get existing policy and merge
        try:
            existing = s3.get_bucket_policy(Bucket=bucket_name)
            existing_policy = json.loads(existing['Policy'])
            existing_policy['Statement'].extend(ssl_policy['Statement'])
            ssl_policy = existing_policy
        except s3.exceptions.NoSuchBucketPolicy:
            pass
        
        s3.put_bucket_policy(Bucket=bucket_name, Policy=json.dumps(ssl_policy))
        logger.info(f"Added SSL-only policy to: {bucket_name}")
        notify_remediation("S3 SSL Policy Added", bucket_name, "AUTOMATED")
    except Exception as e:
        logger.error(f"Failed to add SSL policy to {bucket_name}: {str(e)}")

def remediate_security_group(finding):
    """Remove unrestricted access from security group."""
    sg_id = None
    for resource in finding.get('Resources', []):
        if resource.get('Type') == 'AwsEc2SecurityGroup':
            sg_id = resource.get('Id', '').split('/')[-1]
            break
    
    if sg_id:
        try:
            # Get current rules
            sg = ec2.describe_security_groups(GroupIds=[sg_id])['SecurityGroups'][0]
            
            # Find and remove 0.0.0.0/0 rules for sensitive ports
            sensitive_ports = [22, 3389, 3306, 5432, 1433, 27017]
            
            for rule in sg.get('IpPermissions', []):
                port = rule.get('FromPort')
                if port in sensitive_ports:
                    for ip_range in rule.get('IpRanges', []):
                        if ip_range.get('CidrIp') == '0.0.0.0/0':
                            ec2.revoke_security_group_ingress(
                                GroupId=sg_id,
                                IpPermissions=[{
                                    'IpProtocol': rule['IpProtocol'],
                                    'FromPort': port,
                                    'ToPort': rule.get('ToPort', port),
                                    'IpRanges': [{'CidrIp': '0.0.0.0/0'}]
                                }]
                            )
                            logger.info(f"Removed 0.0.0.0/0 from port {port} on {sg_id}")
            
            notify_remediation("Security Group Hardened", sg_id, "AUTOMATED")
            update_finding_status(finding, 'RESOLVED')
        except Exception as e:
            logger.error(f"Failed to remediate security group {sg_id}: {str(e)}")

def remediate_unused_credentials(finding):
    """Disable unused IAM credentials."""
    # This should notify rather than auto-disable to avoid breaking things
    user_name = None
    for resource in finding.get('Resources', []):
        if resource.get('Type') == 'AwsIamUser':
            user_name = resource.get('Id', '').split('/')[-1]
            break
    
    if user_name:
        notify_finding(finding, f"Unused credentials detected for {user_name}. Manual review required.")

def isolate_ec2_instance(instance_id, finding_type):
    """Isolate a potentially compromised EC2 instance."""
    try:
        # Create isolation security group if not exists
        vpc_id = ec2.describe_instances(InstanceIds=[instance_id])['Reservations'][0]['Instances'][0]['VpcId']
        
        isolation_sg_name = f"{PROJECT_NAME}-{ENVIRONMENT}-isolation-sg"
        
        try:
            sg = ec2.describe_security_groups(
                Filters=[
                    {'Name': 'group-name', 'Values': [isolation_sg_name]},
                    {'Name': 'vpc-id', 'Values': [vpc_id]}
                ]
            )['SecurityGroups']
            
            if not sg:
                sg = ec2.create_security_group(
                    GroupName=isolation_sg_name,
                    Description='Isolation SG for incident response - no traffic',
                    VpcId=vpc_id
                )
                isolation_sg_id = sg['GroupId']
                
                # Remove default egress
                ec2.revoke_security_group_egress(
                    GroupId=isolation_sg_id,
                    IpPermissions=[{
                        'IpProtocol': '-1',
                        'IpRanges': [{'CidrIp': '0.0.0.0/0'}]
                    }]
                )
            else:
                isolation_sg_id = sg[0]['GroupId']
        except Exception as e:
            logger.error(f"Failed to get/create isolation SG: {str(e)}")
            return
        
        # Apply isolation SG
        ec2.modify_instance_attribute(
            InstanceId=instance_id,
            Groups=[isolation_sg_id]
        )
        
        logger.info(f"Isolated instance {instance_id} due to {finding_type}")
        notify_remediation("EC2 Instance Isolated", instance_id, f"AUTOMATED - {finding_type}")
        
    except Exception as e:
        logger.error(f"Failed to isolate instance {instance_id}: {str(e)}")
        notify_error(f"Failed to isolate {instance_id}: {str(e)}", {'instance_id': instance_id})

def disable_access_key(user_name, access_key_id, finding_type):
    """Disable a compromised access key."""
    try:
        iam.update_access_key(
            UserName=user_name,
            AccessKeyId=access_key_id,
            Status='Inactive'
        )
        logger.info(f"Disabled access key {access_key_id} for user {user_name}")
        notify_remediation("Access Key Disabled", f"{user_name}/{access_key_id}", f"AUTOMATED - {finding_type}")
    except Exception as e:
        logger.error(f"Failed to disable access key: {str(e)}")

def update_finding_status(finding, status):
    """Update Security Hub finding status."""
    try:
        securityhub.batch_update_findings(
            FindingIdentifiers=[{
                'Id': finding['Id'],
                'ProductArn': finding['ProductArn']
            }],
            Workflow={'Status': status}
        )
    except Exception as e:
        logger.error(f"Failed to update finding status: {str(e)}")

def notify_remediation(action, resource, method):
    """Send SNS notification for remediation action."""
    message = f"""
Auto-Remediation Action Taken
=============================
Action: {action}
Resource: {resource}
Method: {method}
Environment: {ENVIRONMENT}
Project: {PROJECT_NAME}
"""
    sns.publish(TopicArn=SNS_TOPIC_ARN, Message=message, Subject=f"[{ENVIRONMENT}] Auto-Remediation: {action}")

def notify_finding(finding, message):
    """Send SNS notification for finding that needs attention."""
    severity = finding.get('Severity', {}).get('Label', 'UNKNOWN')
    title = finding.get('Title', 'Unknown Finding')
    
    notification = f"""
Security Finding Requires Attention
===================================
Severity: {severity}
Title: {title}
Message: {message}
Environment: {ENVIRONMENT}
"""
    sns.publish(TopicArn=SNS_TOPIC_ARN, Message=notification, Subject=f"[{ENVIRONMENT}] Security Finding: {severity}")

def notify_compliance(rule, resource, message):
    """Send SNS notification for compliance issue."""
    notification = f"""
Config Compliance Issue
=======================
Rule: {rule}
Resource: {resource}
Message: {message}
Environment: {ENVIRONMENT}
"""
    sns.publish(TopicArn=SNS_TOPIC_ARN, Message=notification, Subject=f"[{ENVIRONMENT}] Compliance: {rule}")

def notify_guardduty(detail):
    """Send SNS notification for GuardDuty finding."""
    severity = detail.get('severity', 0)
    finding_type = detail.get('type', 'Unknown')
    description = detail.get('description', '')
    
    notification = f"""
GuardDuty Security Finding
==========================
Type: {finding_type}
Severity: {severity}
Description: {description}
Environment: {ENVIRONMENT}
"""
    sns.publish(TopicArn=SNS_TOPIC_ARN, Message=notification, Subject=f"[{ENVIRONMENT}] GuardDuty: Severity {severity}")

def notify_error(error_message, event):
    """Send SNS notification for remediation errors."""
    notification = f"""
Auto-Remediation Error
======================
Error: {error_message}
Event: {json.dumps(event, indent=2)[:1000]}
Environment: {ENVIRONMENT}
"""
    sns.publish(TopicArn=SNS_TOPIC_ARN, Message=notification, Subject=f"[{ENVIRONMENT}] Remediation Error")
    EOF
    filename = "index.py"
  }
}

# IAM Role for Auto-Remediation Lambda
resource "aws_iam_role" "auto_remediation" {
  name = "${var.project_name}-${var.environment}-auto-remediation-role"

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

  tags = {
    Name      = "${var.project_name}-${var.environment}-auto-remediation-role"
    Framework = "NIST-RS.RP"
  }
}

resource "aws_iam_role_policy" "auto_remediation" {
  name = "${var.project_name}-${var.environment}-auto-remediation-policy"
  role = aws_iam_role.auto_remediation.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "EC2Remediation"
        Effect = "Allow"
        Action = [
          "ec2:DescribeInstances",
          "ec2:DescribeSecurityGroups",
          "ec2:CreateSecurityGroup",
          "ec2:ModifyInstanceAttribute",
          "ec2:RevokeSecurityGroupIngress",
          "ec2:RevokeSecurityGroupEgress"
        ]
        Resource = "*"
      },
      {
        Sid    = "S3Remediation"
        Effect = "Allow"
        Action = [
          "s3:GetBucketPolicy",
          "s3:PutBucketPolicy",
          "s3:PutPublicAccessBlock"
        ]
        Resource = "*"
      },
      {
        Sid    = "IAMRemediation"
        Effect = "Allow"
        Action = [
          "iam:UpdateAccessKey",
          "iam:GetUser"
        ]
        Resource = "*"
      },
      {
        Sid    = "SecurityHub"
        Effect = "Allow"
        Action = [
          "securityhub:BatchUpdateFindings"
        ]
        Resource = "*"
      },
      {
        Sid    = "SNSPublish"
        Effect = "Allow"
        Action = [
          "sns:Publish"
        ]
        Resource = aws_sns_topic.security_alerts.arn
      },
      {
        Sid    = "CloudWatchLogs"
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "arn:aws:logs:*:*:*"
      },
      {
        Sid    = "XRayTracing"
        Effect = "Allow"
        Action = [
          "xray:PutTraceSegments",
          "xray:PutTelemetryRecords"
        ]
        Resource = "*"
      }
    ]
  })
}

# Lambda Log Group
resource "aws_cloudwatch_log_group" "auto_remediation" {
  name              = "/aws/lambda/${aws_lambda_function.auto_remediation.function_name}"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.main.arn

  tags = {
    Name = "${var.project_name}-${var.environment}-auto-remediation-logs"
  }
}

# -----------------------------------------------------------------------------
# EventBridge Rules for Auto-Remediation Triggers
# -----------------------------------------------------------------------------

# Security Hub Findings Trigger
resource "aws_cloudwatch_event_rule" "auto_remediation_securityhub" {
  name        = "${var.project_name}-${var.environment}-remediate-securityhub"
  description = "Trigger auto-remediation for Security Hub findings"

  event_pattern = jsonencode({
    source      = ["aws.securityhub"]
    detail-type = ["Security Hub Findings - Imported"]
    detail = {
      findings = {
        Severity = {
          Label = ["CRITICAL", "HIGH"]
        }
        Workflow = {
          Status = ["NEW"]
        }
        RecordState = ["ACTIVE"]
      }
    }
  })

  tags = {
    Name      = "${var.project_name}-${var.environment}-securityhub-remediation"
    Framework = "NIST-RS.RP"
  }
}

resource "aws_cloudwatch_event_target" "auto_remediation_securityhub" {
  rule      = aws_cloudwatch_event_rule.auto_remediation_securityhub.name
  target_id = "AutoRemediation"
  arn       = aws_lambda_function.auto_remediation.arn
}

resource "aws_lambda_permission" "auto_remediation_securityhub" {
  statement_id  = "AllowSecurityHub"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.auto_remediation.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.auto_remediation_securityhub.arn
}

# Config Compliance Trigger
resource "aws_cloudwatch_event_rule" "auto_remediation_config" {
  name        = "${var.project_name}-${var.environment}-remediate-config"
  description = "Trigger auto-remediation for Config compliance changes"

  event_pattern = jsonencode({
    source      = ["aws.config"]
    detail-type = ["Config Rules Compliance Change"]
    detail = {
      messageType = ["ComplianceChangeNotification"]
      newEvaluationResult = {
        complianceType = ["NON_COMPLIANT"]
      }
    }
  })

  tags = {
    Name      = "${var.project_name}-${var.environment}-config-remediation"
    Framework = "NIST-RS.RP"
  }
}

resource "aws_cloudwatch_event_target" "auto_remediation_config" {
  rule      = aws_cloudwatch_event_rule.auto_remediation_config.name
  target_id = "AutoRemediation"
  arn       = aws_lambda_function.auto_remediation.arn
}

resource "aws_lambda_permission" "auto_remediation_config" {
  statement_id  = "AllowConfig"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.auto_remediation.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.auto_remediation_config.arn
}

# GuardDuty High Severity Trigger
resource "aws_cloudwatch_event_rule" "auto_remediation_guardduty" {
  name        = "${var.project_name}-${var.environment}-remediate-guardduty"
  description = "Trigger auto-remediation for high-severity GuardDuty findings"

  event_pattern = jsonencode({
    source      = ["aws.guardduty"]
    detail-type = ["GuardDuty Finding"]
    detail = {
      severity = [{ numeric = [">=", 7] }]
    }
  })

  tags = {
    Name      = "${var.project_name}-${var.environment}-guardduty-remediation"
    Framework = "NIST-RS.RP,RS.MI"
  }
}

resource "aws_cloudwatch_event_target" "auto_remediation_guardduty" {
  rule      = aws_cloudwatch_event_rule.auto_remediation_guardduty.name
  target_id = "AutoRemediation"
  arn       = aws_lambda_function.auto_remediation.arn
}

resource "aws_lambda_permission" "auto_remediation_guardduty" {
  statement_id  = "AllowGuardDuty"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.auto_remediation.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.auto_remediation_guardduty.arn
}

# -----------------------------------------------------------------------------
# CloudWatch Alarm for Remediation Failures
# -----------------------------------------------------------------------------

resource "aws_cloudwatch_metric_alarm" "remediation_errors" {
  alarm_name          = "${var.project_name}-${var.environment}-remediation-errors"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "Errors"
  namespace           = "AWS/Lambda"
  period              = 300
  statistic           = "Sum"
  threshold           = 0
  alarm_description   = "Auto-remediation Lambda errors detected"

  dimensions = {
    FunctionName = aws_lambda_function.auto_remediation.function_name
  }

  alarm_actions = [aws_sns_topic.security_alerts.arn]

  tags = {
    Name      = "${var.project_name}-${var.environment}-remediation-errors-alarm"
    Framework = "NIST-RS.RP"
  }
}
