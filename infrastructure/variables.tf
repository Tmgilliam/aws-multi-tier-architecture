# Variables — AWS Multi-Tier ERP Architecture

variable "aws_region" {
  description = "AWS region for deployment"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)"
  type        = string
  default     = "prod"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be dev, staging, or prod."
  }
}

variable "project_name" {
  description = "Project name used in resource naming and tags"
  type        = string
  default     = "erp-multi-tier"
}

variable "owner" {
  description = "Resource owner tag"
  type        = string
  default     = "Dr. Tatianna Gilliam"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "availability_zones" {
  description = "Availability zones (must be 3 for HA design)"
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b", "us-east-1c"]
}

variable "public_subnet_cidrs" {
  description = "CIDR blocks for public subnets (one per AZ)"
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
}

variable "private_subnet_cidrs" {
  description = "CIDR blocks for private application subnets (one per AZ)"
  type        = list(string)
  default     = ["10.0.11.0/24", "10.0.12.0/24", "10.0.13.0/24"]
}

variable "database_subnet_cidrs" {
  description = "CIDR blocks for isolated database subnets (one per AZ)"
  type        = list(string)
  default     = ["10.0.21.0/24", "10.0.22.0/24", "10.0.23.0/24"]
}

variable "instance_type" {
  description = "EC2 instance type for application tier"
  type        = string
  default     = "t3.medium"
}

variable "asg_min_size" {
  description = "Auto Scaling Group minimum size"
  type        = number
  default     = 2
}

variable "asg_desired_capacity" {
  description = "Auto Scaling Group desired capacity"
  type        = number
  default     = 2
}

variable "asg_max_size" {
  description = "Auto Scaling Group maximum size"
  type        = number
  default     = 10
}

variable "app_port" {
  description = "Application listening port"
  type        = number
  default     = 8080
}

variable "db_instance_class" {
  description = "RDS instance class"
  type        = string
  default     = "db.t3.medium"
}

variable "db_name" {
  description = "ERP database name"
  type        = string
  default     = "erpdb"
}

variable "db_username" {
  description = "RDS master username"
  type        = string
  default     = "erpadmin"
  sensitive   = true
}

variable "db_allocated_storage" {
  description = "RDS allocated storage in GB"
  type        = number
  default     = 100
}

variable "cache_node_type" {
  description = "ElastiCache node type"
  type        = string
  default     = "cache.t3.micro"
}

variable "domain_name" {
  description = "Domain name for Route 53 (leave empty to skip DNS resources)"
  type        = string
  default     = ""
}

variable "certificate_arn" {
  description = "ACM certificate ARN for ALB HTTPS listener (required for prod)"
  type        = string
  default     = ""
}

variable "flow_log_retention_days" {
  description = "CloudWatch log retention for VPC flow logs"
  type        = number
  default     = 30
}

variable "tags" {
  description = "Additional tags applied to all resources"
  type        = map(string)
  default     = {}
}

# -----------------------------------------------------------------------------
# Enterprise Security & Alerting Variables
# -----------------------------------------------------------------------------

variable "alert_email" {
  description = "Email address for security and operational alerts"
  type        = string
  default     = ""
}

variable "enable_guardduty" {
  description = "Enable Amazon GuardDuty threat detection"
  type        = bool
  default     = true
}

variable "enable_securityhub" {
  description = "Enable AWS Security Hub"
  type        = bool
  default     = true
}

variable "enable_config" {
  description = "Enable AWS Config for compliance monitoring"
  type        = bool
  default     = true
}

# -----------------------------------------------------------------------------
# FinOps & Budget Variables
# -----------------------------------------------------------------------------

variable "monthly_budget_amount" {
  description = "Monthly budget limit in USD for cost alerts"
  type        = number
  default     = 1000
}

variable "budget_alert_threshold" {
  description = "Percentage threshold for budget alerts (e.g., 80 = 80%)"
  type        = number
  default     = 80
}

# -----------------------------------------------------------------------------
# Chaos Engineering Variables
# -----------------------------------------------------------------------------

variable "enable_chaos_experiments" {
  description = "Enable AWS FIS chaos engineering experiments"
  type        = bool
  default     = true
}

# -----------------------------------------------------------------------------
# DR & Backup Variables
# -----------------------------------------------------------------------------

variable "backup_retention_days" {
  description = "Number of days to retain backups"
  type        = number
  default     = 35
}

variable "enable_cross_region_backup" {
  description = "Enable cross-region backup replication"
  type        = bool
  default     = true
}

variable "dr_region" {
  description = "DR region for cross-region backups"
  type        = string
  default     = "us-west-2"
}
