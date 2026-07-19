# Outputs — AWS Multi-Tier ERP Architecture
# Comprehensive outputs for operations, testing, and integration

# -----------------------------------------------------------------------------
# Network Outputs
# -----------------------------------------------------------------------------

output "vpc_id" {
  description = "VPC ID"
  value       = aws_vpc.main.id
}

output "vpc_cidr" {
  description = "VPC CIDR block"
  value       = aws_vpc.main.cidr_block
}

output "public_subnet_ids" {
  description = "Public subnet IDs"
  value       = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  description = "Private subnet IDs"
  value       = aws_subnet.private[*].id
}

output "database_subnet_ids" {
  description = "Database subnet IDs"
  value       = aws_subnet.database[*].id
}

output "nat_gateway_ips" {
  description = "NAT Gateway Elastic IPs"
  value       = aws_eip.nat[*].public_ip
}

# -----------------------------------------------------------------------------
# Compute Outputs
# -----------------------------------------------------------------------------

output "alb_dns_name" {
  description = "Application Load Balancer DNS name"
  value       = aws_lb.main.dns_name
}

output "alb_arn" {
  description = "Application Load Balancer ARN"
  value       = aws_lb.main.arn
}

output "alb_zone_id" {
  description = "ALB hosted zone ID (for Route 53 alias records)"
  value       = aws_lb.main.zone_id
}

output "target_group_arn" {
  description = "ALB target group ARN"
  value       = aws_lb_target_group.app.arn
}

output "asg_name" {
  description = "Auto Scaling Group name"
  value       = aws_autoscaling_group.app.name
}

output "asg_arn" {
  description = "Auto Scaling Group ARN"
  value       = aws_autoscaling_group.app.arn
}

output "launch_template_id" {
  description = "Launch template ID"
  value       = aws_launch_template.app.id
}

# -----------------------------------------------------------------------------
# Database Outputs
# -----------------------------------------------------------------------------

output "rds_primary_endpoint" {
  description = "RDS primary endpoint"
  value       = aws_db_instance.primary.endpoint
  sensitive   = true
}

output "rds_primary_identifier" {
  description = "RDS primary instance identifier"
  value       = aws_db_instance.primary.identifier
}

output "rds_primary_arn" {
  description = "RDS primary instance ARN"
  value       = aws_db_instance.primary.arn
}

output "rds_replica_endpoint" {
  description = "RDS read replica endpoint"
  value       = aws_db_instance.read_replica.endpoint
  sensitive   = true
}

output "redis_primary_endpoint" {
  description = "ElastiCache Redis primary endpoint"
  value       = aws_elasticache_replication_group.redis.primary_endpoint_address
  sensitive   = true
}

output "redis_reader_endpoint" {
  description = "ElastiCache Redis reader endpoint"
  value       = aws_elasticache_replication_group.redis.reader_endpoint_address
  sensitive   = true
}

output "redis_replication_group_id" {
  description = "ElastiCache replication group ID"
  value       = aws_elasticache_replication_group.redis.id
}

# -----------------------------------------------------------------------------
# Security Outputs
# -----------------------------------------------------------------------------

output "kms_key_arn" {
  description = "KMS key ARN"
  value       = aws_kms_key.main.arn
}

output "kms_key_id" {
  description = "KMS key ID"
  value       = aws_kms_key.main.key_id
}

output "db_secret_arn" {
  description = "Secrets Manager ARN for DB credentials"
  value       = aws_secretsmanager_secret.db_credentials.arn
}

output "redis_secret_arn" {
  description = "Secrets Manager ARN for Redis AUTH"
  value       = aws_secretsmanager_secret.redis_auth.arn
}

output "waf_web_acl_arn" {
  description = "WAF Web ACL ARN"
  value       = aws_wafv2_web_acl.main.arn
}

output "app_role_arn" {
  description = "Application IAM role ARN"
  value       = aws_iam_role.app.arn
}

# -----------------------------------------------------------------------------
# Security Baseline Outputs
# -----------------------------------------------------------------------------

output "guardduty_detector_id" {
  description = "GuardDuty detector ID"
  value       = aws_guardduty_detector.main.id
}

output "cloudtrail_arn" {
  description = "CloudTrail ARN"
  value       = aws_cloudtrail.main.arn
}

output "cloudtrail_bucket" {
  description = "CloudTrail S3 bucket name"
  value       = aws_s3_bucket.cloudtrail.id
}

output "config_recorder_id" {
  description = "AWS Config recorder ID"
  value       = aws_config_configuration_recorder.main.id
}

output "security_alerts_topic_arn" {
  description = "SNS topic ARN for security alerts"
  value       = aws_sns_topic.security_alerts.arn
}

# -----------------------------------------------------------------------------
# Observability Outputs
# -----------------------------------------------------------------------------

output "ops_alerts_topic_arn" {
  description = "SNS topic ARN for operational alerts"
  value       = aws_sns_topic.ops_alerts.arn
}

output "cloudwatch_dashboard_name" {
  description = "CloudWatch dashboard name"
  value       = aws_cloudwatch_dashboard.golden_signals.dashboard_name
}

output "flow_logs_log_group" {
  description = "VPC Flow Logs CloudWatch log group"
  value       = aws_cloudwatch_log_group.flow_logs.name
}

output "cloudtrail_log_group" {
  description = "CloudTrail CloudWatch log group"
  value       = aws_cloudwatch_log_group.cloudtrail.name
}

# -----------------------------------------------------------------------------
# Backup Outputs
# -----------------------------------------------------------------------------

output "backup_vault_name" {
  description = "AWS Backup vault name"
  value       = aws_backup_vault.main.name
}

output "backup_vault_arn" {
  description = "AWS Backup vault ARN"
  value       = aws_backup_vault.main.arn
}

output "backup_plan_id" {
  description = "AWS Backup plan ID"
  value       = aws_backup_plan.main.id
}

# -----------------------------------------------------------------------------
# Chaos Engineering Outputs
# -----------------------------------------------------------------------------

output "fis_experiment_templates" {
  description = "AWS FIS experiment template IDs"
  value = var.enable_chaos_experiments ? {
    terminate_instance = aws_fis_experiment_template.terminate_instance[0].id
    cpu_stress         = aws_fis_experiment_template.cpu_stress[0].id
    network_latency    = aws_fis_experiment_template.network_latency[0].id
    rds_failover       = var.environment == "staging" ? aws_fis_experiment_template.rds_failover[0].id : null
    redis_failover     = var.environment == "staging" ? aws_fis_experiment_template.redis_failover[0].id : null
    az_outage          = var.environment == "staging" ? aws_fis_experiment_template.az_outage[0].id : null
  } : {}
}

# -----------------------------------------------------------------------------
# Environment Info
# -----------------------------------------------------------------------------

output "environment" {
  description = "Deployment environment"
  value       = var.environment
}

output "region" {
  description = "AWS region"
  value       = var.aws_region
}

output "account_id" {
  description = "AWS account ID"
  value       = data.aws_caller_identity.current.account_id
}

# -----------------------------------------------------------------------------
# Connection Strings (for application configuration)
# -----------------------------------------------------------------------------

output "connection_info" {
  description = "Connection information for applications"
  sensitive   = true
  value = {
    alb_endpoint       = "http://${aws_lb.main.dns_name}"
    db_secret_arn      = aws_secretsmanager_secret.db_credentials.arn
    redis_secret_arn   = aws_secretsmanager_secret.redis_auth.arn
    kms_key_arn        = aws_kms_key.main.arn
  }
}

# -----------------------------------------------------------------------------
# URLs for Console Access
# -----------------------------------------------------------------------------

output "console_urls" {
  description = "AWS Console URLs for key resources"
  value = {
    cloudwatch_dashboard = "https://${var.aws_region}.console.aws.amazon.com/cloudwatch/home?region=${var.aws_region}#dashboards:name=${aws_cloudwatch_dashboard.golden_signals.dashboard_name}"
    guardduty            = "https://${var.aws_region}.console.aws.amazon.com/guardduty/home?region=${var.aws_region}#/findings"
    security_hub         = "https://${var.aws_region}.console.aws.amazon.com/securityhub/home?region=${var.aws_region}#/findings"
    config               = "https://${var.aws_region}.console.aws.amazon.com/config/home?region=${var.aws_region}#/dashboard"
    cost_explorer        = "https://console.aws.amazon.com/cost-management/home#/cost-explorer"
  }
}
