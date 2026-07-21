# Production Environment Configuration
# Enterprise-grade settings for production workloads

environment = "prod"
aws_region  = "us-east-1"

# Networking - Full 3-AZ deployment
availability_zones    = ["us-east-1a", "us-east-1b", "us-east-1c"]
public_subnet_cidrs   = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
private_subnet_cidrs  = ["10.0.11.0/24", "10.0.12.0/24", "10.0.13.0/24"]
database_subnet_cidrs = ["10.0.21.0/24", "10.0.22.0/24", "10.0.23.0/24"]

# Compute - Production sizing
instance_type        = "t3.medium"
asg_min_size         = 2
asg_desired_capacity = 3
asg_max_size         = 10

# Database - Production sizing
db_instance_class    = "db.t3.medium"
db_allocated_storage = 100

# Cache - Production sizing
cache_node_type = "cache.t3.medium"

# Security - Full suite with extended retention
enable_guardduty        = true
enable_securityhub      = true
enable_config           = true
flow_log_retention_days = 90

# FinOps
monthly_budget_amount  = 1500
budget_alert_threshold = 80

# Chaos Engineering - Disabled in prod (run via scheduled game days in staging)
enable_chaos_experiments = false

# Backups - Extended retention with cross-region
backup_retention_days      = 35
enable_cross_region_backup = true
dr_region                  = "us-west-2"
