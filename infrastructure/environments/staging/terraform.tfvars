# Staging Environment Configuration
# Production-like settings for integration testing

environment = "staging"
aws_region  = "us-east-1"

# Networking - 2 AZs for cost balance
availability_zones = ["us-east-1a", "us-east-1b", "us-east-1c"]

# Compute - Production-like sizing
instance_type        = "t3.medium"
asg_min_size         = 2
asg_desired_capacity = 2
asg_max_size         = 6

# Database - Production-like
db_instance_class    = "db.t3.medium"
db_allocated_storage = 100

# Cache
cache_node_type = "cache.t3.small"

# Security - Full suite
enable_guardduty     = true
enable_securityhub   = true
enable_config        = true
flow_log_retention_days = 30

# FinOps
monthly_budget_amount  = 600
budget_alert_threshold = 80

# Chaos Engineering - Enabled for testing
enable_chaos_experiments = true

# Backups
backup_retention_days      = 14
enable_cross_region_backup = true
dr_region                  = "us-west-2"
