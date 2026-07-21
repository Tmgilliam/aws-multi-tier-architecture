# Development Environment Configuration
# Cost-optimized settings for development workloads

environment = "dev"
aws_region  = "us-east-1"

# Networking - Single NAT for cost savings
availability_zones = ["us-east-1a", "us-east-1b"]

# Compute - Minimal instances
instance_type        = "t3.small"
asg_min_size         = 1
asg_desired_capacity = 1
asg_max_size         = 3

# Database - Smaller instances
db_instance_class    = "db.t3.small"
db_allocated_storage = 50

# Cache - Minimal
cache_node_type = "cache.t3.micro"

# Security - All enabled but fewer retention days
enable_guardduty     = true
enable_securityhub   = true
enable_config        = true
flow_log_retention_days = 7

# FinOps
monthly_budget_amount  = 300
budget_alert_threshold = 80

# Chaos Engineering - Disabled in dev
enable_chaos_experiments = false

# Backups
backup_retention_days      = 7
enable_cross_region_backup = false
