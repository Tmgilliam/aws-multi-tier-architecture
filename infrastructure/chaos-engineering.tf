# Chaos Engineering — AWS Fault Injection Simulator (FIS)
# Reliability testing and resilience validation
# Azure equivalent: Azure Chaos Studio

# -----------------------------------------------------------------------------
# FIS IAM Role
# -----------------------------------------------------------------------------

resource "aws_iam_role" "fis" {
  count = var.enable_chaos_experiments ? 1 : 0
  name  = "${var.project_name}-${var.environment}-fis-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "fis.amazonaws.com"
      }
    }]
  })

  tags = {
    Name = "${var.project_name}-${var.environment}-fis-role"
  }
}

resource "aws_iam_role_policy" "fis" {
  count = var.enable_chaos_experiments ? 1 : 0
  name  = "${var.project_name}-${var.environment}-fis-policy"
  role  = aws_iam_role.fis[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "EC2Actions"
        Effect = "Allow"
        Action = [
          "ec2:DescribeInstances",
          "ec2:TerminateInstances",
          "ec2:StopInstances",
          "ec2:StartInstances",
          "ec2:RebootInstances"
        ]
        Resource = "*"
        Condition = {
          StringEquals = {
            "ec2:ResourceTag/Project" = var.project_name
          }
        }
      },
      {
        Sid    = "EC2DescribeAll"
        Effect = "Allow"
        Action = [
          "ec2:DescribeInstances",
          "ec2:DescribeTags"
        ]
        Resource = "*"
      },
      {
        Sid    = "ASGActions"
        Effect = "Allow"
        Action = [
          "autoscaling:DescribeAutoScalingGroups",
          "autoscaling:SuspendProcesses",
          "autoscaling:ResumeProcesses"
        ]
        Resource = "*"
      },
      {
        Sid    = "RDSActions"
        Effect = "Allow"
        Action = [
          "rds:DescribeDBInstances",
          "rds:FailoverDBCluster",
          "rds:RebootDBInstance"
        ]
        Resource = "*"
      },
      {
        Sid    = "ElastiCacheActions"
        Effect = "Allow"
        Action = [
          "elasticache:DescribeReplicationGroups",
          "elasticache:TestFailover"
        ]
        Resource = "*"
      },
      {
        Sid    = "SSMActions"
        Effect = "Allow"
        Action = [
          "ssm:SendCommand",
          "ssm:GetCommandInvocation",
          "ssm:ListCommands",
          "ssm:ListCommandInvocations",
          "ssm:DescribeInstanceInformation"
        ]
        Resource = "*"
      },
      {
        Sid    = "CloudWatchActions"
        Effect = "Allow"
        Action = [
          "cloudwatch:DescribeAlarms",
          "cloudwatch:GetMetricData"
        ]
        Resource = "*"
      },
      {
        Sid    = "LogsActions"
        Effect = "Allow"
        Action = [
          "logs:CreateLogDelivery",
          "logs:GetLogDelivery",
          "logs:UpdateLogDelivery",
          "logs:DeleteLogDelivery",
          "logs:ListLogDeliveries"
        ]
        Resource = "*"
      }
    ]
  })
}

# -----------------------------------------------------------------------------
# FIS Experiment: Terminate Random EC2 Instance
# Purpose: Validate ASG self-healing and session persistence in Redis
# -----------------------------------------------------------------------------

resource "aws_fis_experiment_template" "terminate_instance" {
  count       = var.enable_chaos_experiments ? 1 : 0
  description = "Terminate a random EC2 instance to test ASG recovery"
  role_arn    = aws_iam_role.fis[0].arn

  stop_condition {
    source = "aws:cloudwatch:alarm"
    value  = aws_cloudwatch_metric_alarm.unhealthy_hosts.arn
  }

  action {
    name      = "TerminateInstance"
    action_id = "aws:ec2:terminate-instances"

    target {
      key   = "Instances"
      value = "asg-instances"
    }
  }

  target {
    name           = "asg-instances"
    resource_type  = "aws:ec2:instance"
    selection_mode = "COUNT(1)"

    resource_tag {
      key   = "aws:autoscaling:groupName"
      value = aws_autoscaling_group.app.name
    }
  }

  log_configuration {
    cloudwatch_logs_configuration {
      log_group_arn = "${aws_cloudwatch_log_group.fis[0].arn}:*"
    }
    log_schema_version = 2
  }

  tags = {
    Name        = "${var.project_name}-${var.environment}-fis-terminate-instance"
    Experiment  = "instance-termination"
    RiskLevel   = "medium"
    Purpose     = "Test ASG self-healing"
  }
}

# -----------------------------------------------------------------------------
# FIS Experiment: CPU Stress Test
# Purpose: Validate auto-scaling policies trigger correctly
# -----------------------------------------------------------------------------

resource "aws_fis_experiment_template" "cpu_stress" {
  count       = var.enable_chaos_experiments ? 1 : 0
  description = "CPU stress test to validate auto-scaling"
  role_arn    = aws_iam_role.fis[0].arn

  stop_condition {
    source = "none"
  }

  action {
    name      = "CPUStress"
    action_id = "aws:ssm:send-command"

    parameter {
      key   = "documentArn"
      value = "arn:aws:ssm:${var.aws_region}::document/AWSFIS-Run-CPU-Stress"
    }

    parameter {
      key   = "documentParameters"
      value = jsonencode({
        DurationSeconds = "300"
        CPU             = "90"
      })
    }

    parameter {
      key   = "duration"
      value = "PT6M"
    }

    target {
      key   = "Instances"
      value = "asg-instances"
    }
  }

  target {
    name           = "asg-instances"
    resource_type  = "aws:ec2:instance"
    selection_mode = "COUNT(1)"

    resource_tag {
      key   = "aws:autoscaling:groupName"
      value = aws_autoscaling_group.app.name
    }
  }

  log_configuration {
    cloudwatch_logs_configuration {
      log_group_arn = "${aws_cloudwatch_log_group.fis[0].arn}:*"
    }
    log_schema_version = 2
  }

  tags = {
    Name        = "${var.project_name}-${var.environment}-fis-cpu-stress"
    Experiment  = "cpu-stress"
    RiskLevel   = "low"
    Purpose     = "Test auto-scaling triggers"
  }
}

# -----------------------------------------------------------------------------
# FIS Experiment: Network Latency Injection
# Purpose: Validate application timeout handling
# -----------------------------------------------------------------------------

resource "aws_fis_experiment_template" "network_latency" {
  count       = var.enable_chaos_experiments ? 1 : 0
  description = "Inject network latency to test timeout handling"
  role_arn    = aws_iam_role.fis[0].arn

  stop_condition {
    source = "none"
  }

  action {
    name      = "InjectLatency"
    action_id = "aws:ssm:send-command"

    parameter {
      key   = "documentArn"
      value = "arn:aws:ssm:${var.aws_region}::document/AWSFIS-Run-Network-Latency"
    }

    parameter {
      key   = "documentParameters"
      value = jsonencode({
        DurationSeconds    = "180"
        DelayMilliseconds  = "500"
        JitterMilliseconds = "100"
        Interface          = "eth0"
      })
    }

    parameter {
      key   = "duration"
      value = "PT4M"
    }

    target {
      key   = "Instances"
      value = "asg-instances"
    }
  }

  target {
    name           = "asg-instances"
    resource_type  = "aws:ec2:instance"
    selection_mode = "COUNT(1)"

    resource_tag {
      key   = "aws:autoscaling:groupName"
      value = aws_autoscaling_group.app.name
    }
  }

  log_configuration {
    cloudwatch_logs_configuration {
      log_group_arn = "${aws_cloudwatch_log_group.fis[0].arn}:*"
    }
    log_schema_version = 2
  }

  tags = {
    Name        = "${var.project_name}-${var.environment}-fis-network-latency"
    Experiment  = "network-latency"
    RiskLevel   = "medium"
    Purpose     = "Test application timeout handling"
  }
}

# -----------------------------------------------------------------------------
# FIS Experiment: RDS Failover Test
# Purpose: Validate Multi-AZ failover and application reconnection
# -----------------------------------------------------------------------------

resource "aws_fis_experiment_template" "rds_failover" {
  count       = var.enable_chaos_experiments && var.environment == "staging" ? 1 : 0
  description = "Force RDS Multi-AZ failover to test application reconnection"
  role_arn    = aws_iam_role.fis[0].arn

  stop_condition {
    source = "none"
  }

  action {
    name      = "RDSFailover"
    action_id = "aws:rds:reboot-db-instances"

    parameter {
      key   = "forceFailover"
      value = "true"
    }

    target {
      key   = "DBInstances"
      value = "rds-primary"
    }
  }

  target {
    name          = "rds-primary"
    resource_type = "aws:rds:db"
    selection_mode = "ALL"

    resource_arns = [aws_db_instance.primary.arn]
  }

  log_configuration {
    cloudwatch_logs_configuration {
      log_group_arn = "${aws_cloudwatch_log_group.fis[0].arn}:*"
    }
    log_schema_version = 2
  }

  tags = {
    Name        = "${var.project_name}-${var.environment}-fis-rds-failover"
    Experiment  = "rds-failover"
    RiskLevel   = "high"
    Purpose     = "Test Multi-AZ failover and app reconnection"
  }
}

# -----------------------------------------------------------------------------
# FIS Experiment: ElastiCache Failover Test
# Purpose: Validate Redis failover and session continuity
# -----------------------------------------------------------------------------

resource "aws_fis_experiment_template" "redis_failover" {
  count       = var.enable_chaos_experiments && var.environment == "staging" ? 1 : 0
  description = "Force ElastiCache failover to test session continuity"
  role_arn    = aws_iam_role.fis[0].arn

  stop_condition {
    source = "none"
  }

  action {
    name      = "RedisFailover"
    action_id = "aws:elasticache:test-failover"

    target {
      key   = "ReplicationGroups"
      value = "redis-cluster"
    }
  }

  target {
    name           = "redis-cluster"
    resource_type  = "aws:elasticache:replicationgroup"
    selection_mode = "ALL"

    resource_arns = [aws_elasticache_replication_group.redis.arn]
  }

  log_configuration {
    cloudwatch_logs_configuration {
      log_group_arn = "${aws_cloudwatch_log_group.fis[0].arn}:*"
    }
    log_schema_version = 2
  }

  tags = {
    Name        = "${var.project_name}-${var.environment}-fis-redis-failover"
    Experiment  = "redis-failover"
    RiskLevel   = "high"
    Purpose     = "Test session continuity during cache failover"
  }
}

# -----------------------------------------------------------------------------
# FIS Experiment: AZ Outage Simulation
# Purpose: Validate multi-AZ resilience
# -----------------------------------------------------------------------------

resource "aws_fis_experiment_template" "az_outage" {
  count       = var.enable_chaos_experiments && var.environment == "staging" ? 1 : 0
  description = "Simulate AZ outage by terminating instances in one AZ"
  role_arn    = aws_iam_role.fis[0].arn

  stop_condition {
    source = "aws:cloudwatch:alarm"
    value  = aws_cloudwatch_metric_alarm.unhealthy_hosts.arn
  }

  action {
    name      = "TerminateAZInstances"
    action_id = "aws:ec2:terminate-instances"

    target {
      key   = "Instances"
      value = "az-a-instances"
    }
  }

  target {
    name           = "az-a-instances"
    resource_type  = "aws:ec2:instance"
    selection_mode = "ALL"

    resource_tag {
      key   = "aws:autoscaling:groupName"
      value = aws_autoscaling_group.app.name
    }

    filter {
      path   = "Placement.AvailabilityZone"
      values = [var.availability_zones[0]]
    }
  }

  log_configuration {
    cloudwatch_logs_configuration {
      log_group_arn = "${aws_cloudwatch_log_group.fis[0].arn}:*"
    }
    log_schema_version = 2
  }

  tags = {
    Name        = "${var.project_name}-${var.environment}-fis-az-outage"
    Experiment  = "az-outage"
    RiskLevel   = "high"
    Purpose     = "Test multi-AZ resilience"
  }
}

# -----------------------------------------------------------------------------
# FIS Log Group
# -----------------------------------------------------------------------------

resource "aws_cloudwatch_log_group" "fis" {
  count             = var.enable_chaos_experiments ? 1 : 0
  name              = "/aws/fis/${var.project_name}-${var.environment}"
  retention_in_days = 30
  kms_key_id        = aws_kms_key.main.arn

  tags = {
    Name = "${var.project_name}-${var.environment}-fis-logs"
  }
}

# -----------------------------------------------------------------------------
# Game Day Schedule (Optional - for regular chaos testing)
# Runs chaos experiments on a schedule in staging only
# -----------------------------------------------------------------------------

resource "aws_scheduler_schedule" "gameday" {
  count       = var.enable_chaos_experiments && var.environment == "staging" ? 1 : 0
  name        = "${var.project_name}-${var.environment}-gameday"
  group_name  = "default"
  description = "Weekly game day - runs instance termination experiment"

  flexible_time_window {
    mode = "OFF"
  }

  schedule_expression = "cron(0 14 ? * THU *)" # Every Thursday at 2 PM UTC

  target {
    arn      = "arn:aws:scheduler:::aws-sdk:fis:startExperiment"
    role_arn = aws_iam_role.scheduler[0].arn

    input = jsonencode({
      ExperimentTemplateId = aws_fis_experiment_template.terminate_instance[0].id
    })
  }

  state = "DISABLED" # Enable manually when ready for automated game days
}

resource "aws_iam_role" "scheduler" {
  count = var.enable_chaos_experiments && var.environment == "staging" ? 1 : 0
  name  = "${var.project_name}-${var.environment}-scheduler-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "scheduler.amazonaws.com"
      }
    }]
  })
}

resource "aws_iam_role_policy" "scheduler" {
  count = var.enable_chaos_experiments && var.environment == "staging" ? 1 : 0
  name  = "${var.project_name}-${var.environment}-scheduler-policy"
  role  = aws_iam_role.scheduler[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = "fis:StartExperiment"
      Resource = "arn:aws:fis:${var.aws_region}:${data.aws_caller_identity.current.account_id}:experiment-template/*"
    }]
  })
}
