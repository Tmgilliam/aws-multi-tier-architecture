# FinOps Automation — AWS Budgets, Cost Anomaly Detection, Compute Optimizer
# Enterprise cost management and optimization
# Azure equivalent: Azure Cost Management, Azure Advisor

# -----------------------------------------------------------------------------
# AWS Budgets — Cost Alerting
# Azure equivalent: Azure Budgets
# -----------------------------------------------------------------------------

resource "aws_budgets_budget" "monthly" {
  name         = "${var.project_name}-${var.environment}-monthly-budget"
  budget_type  = "COST"
  limit_amount = tostring(var.monthly_budget_amount)
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  cost_filter {
    name   = "TagKeyValue"
    values = ["user:Project$${var.project_name}"]
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = var.budget_alert_threshold
    threshold_type             = "PERCENTAGE"
    notification_type          = "FORECASTED"
    subscriber_email_addresses = var.alert_email != "" ? [var.alert_email] : []
    subscriber_sns_topic_arns  = [aws_sns_topic.ops_alerts.arn]
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 100
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = var.alert_email != "" ? [var.alert_email] : []
    subscriber_sns_topic_arns  = [aws_sns_topic.ops_alerts.arn]
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 120
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = var.alert_email != "" ? [var.alert_email] : []
    subscriber_sns_topic_arns  = [aws_sns_topic.security_alerts.arn]
  }
}

# Service-specific budgets for cost attribution
resource "aws_budgets_budget" "ec2" {
  name         = "${var.project_name}-${var.environment}-ec2-budget"
  budget_type  = "COST"
  limit_amount = tostring(var.monthly_budget_amount * 0.4) # 40% allocation to compute
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  cost_filter {
    name   = "Service"
    values = ["Amazon Elastic Compute Cloud - Compute"]
  }

  cost_filter {
    name   = "TagKeyValue"
    values = ["user:Project$${var.project_name}"]
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 90
    threshold_type             = "PERCENTAGE"
    notification_type          = "FORECASTED"
    subscriber_sns_topic_arns  = [aws_sns_topic.ops_alerts.arn]
  }
}

resource "aws_budgets_budget" "rds" {
  name         = "${var.project_name}-${var.environment}-rds-budget"
  budget_type  = "COST"
  limit_amount = tostring(var.monthly_budget_amount * 0.3) # 30% allocation to database
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  cost_filter {
    name   = "Service"
    values = ["Amazon Relational Database Service"]
  }

  cost_filter {
    name   = "TagKeyValue"
    values = ["user:Project$${var.project_name}"]
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 90
    threshold_type             = "PERCENTAGE"
    notification_type          = "FORECASTED"
    subscriber_sns_topic_arns  = [aws_sns_topic.ops_alerts.arn]
  }
}

resource "aws_budgets_budget" "data_transfer" {
  name         = "${var.project_name}-${var.environment}-data-transfer-budget"
  budget_type  = "COST"
  limit_amount = tostring(var.monthly_budget_amount * 0.1) # 10% allocation to data transfer
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  cost_filter {
    name   = "Service"
    values = ["AWS Data Transfer"]
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 80
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_sns_topic_arns  = [aws_sns_topic.ops_alerts.arn]
  }
}

# -----------------------------------------------------------------------------
# AWS Cost Anomaly Detection
# Azure equivalent: Azure Cost Management anomaly alerts
# -----------------------------------------------------------------------------

resource "aws_ce_anomaly_monitor" "service" {
  name              = "${var.project_name}-${var.environment}-service-monitor"
  monitor_type      = "DIMENSIONAL"
  monitor_dimension = "SERVICE"
}

resource "aws_ce_anomaly_monitor" "linked_account" {
  name         = "${var.project_name}-${var.environment}-account-monitor"
  monitor_type = "CUSTOM"

  monitor_specification = jsonencode({
    And = null
    Or  = null
    Not = null
    Dimensions = {
      Key          = "LINKED_ACCOUNT"
      Values       = [data.aws_caller_identity.current.account_id]
      MatchOptions = null
    }
    Tags        = null
    CostCategories = null
  })
}

resource "aws_ce_anomaly_subscription" "alerts" {
  name      = "${var.project_name}-${var.environment}-anomaly-alerts"
  frequency = "DAILY"

  monitor_arn_list = [
    aws_ce_anomaly_monitor.service.arn,
    aws_ce_anomaly_monitor.linked_account.arn
  ]

  subscriber {
    type    = "SNS"
    address = aws_sns_topic.ops_alerts.arn
  }

  threshold_expression {
    dimension {
      key           = "ANOMALY_TOTAL_IMPACT_PERCENTAGE"
      values        = ["10"]
      match_options = ["GREATER_THAN_OR_EQUAL"]
    }
  }
}

# -----------------------------------------------------------------------------
# Cost Allocation Tags
# -----------------------------------------------------------------------------

resource "aws_ce_cost_allocation_tag" "project" {
  tag_key = "Project"
  status  = "Active"
}

resource "aws_ce_cost_allocation_tag" "environment" {
  tag_key = "Environment"
  status  = "Active"
}

resource "aws_ce_cost_allocation_tag" "owner" {
  tag_key = "Owner"
  status  = "Active"
}

# -----------------------------------------------------------------------------
# Savings Plans Utilization Alerts
# Note: Only applicable if Savings Plans are purchased
# -----------------------------------------------------------------------------

resource "aws_budgets_budget" "savings_plan_utilization" {
  count        = var.environment == "prod" ? 1 : 0
  name         = "${var.project_name}-${var.environment}-savings-plan-utilization"
  budget_type  = "SAVINGS_PLANS_UTILIZATION"
  limit_amount = "80" # Target 80% utilization
  limit_unit   = "PERCENTAGE"
  time_unit    = "MONTHLY"

  cost_types {
    include_credit             = false
    include_discount           = false
    include_other_subscription = false
    include_recurring          = false
    include_refund             = false
    include_subscription       = false
    include_support            = false
    include_tax                = false
    include_upfront            = false
    use_blended                = false
  }

  notification {
    comparison_operator        = "LESS_THAN"
    threshold                  = 80
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_sns_topic_arns  = [aws_sns_topic.ops_alerts.arn]
  }
}

# -----------------------------------------------------------------------------
# Reserved Instance Coverage Alerts
# Note: Only applicable if RIs are purchased
# -----------------------------------------------------------------------------

resource "aws_budgets_budget" "ri_coverage" {
  count        = var.environment == "prod" ? 1 : 0
  name         = "${var.project_name}-${var.environment}-ri-coverage"
  budget_type  = "RI_COVERAGE"
  limit_amount = "70" # Target 70% coverage
  limit_unit   = "PERCENTAGE"
  time_unit    = "MONTHLY"

  cost_types {
    include_credit             = false
    include_discount           = false
    include_other_subscription = false
    include_recurring          = false
    include_refund             = false
    include_subscription       = false
    include_support            = false
    include_tax                = false
    include_upfront            = false
    use_blended                = false
  }

  notification {
    comparison_operator        = "LESS_THAN"
    threshold                  = 70
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_sns_topic_arns  = [aws_sns_topic.ops_alerts.arn]
  }
}

# -----------------------------------------------------------------------------
# Non-Production Scheduling — Stop resources outside business hours
# Azure equivalent: Azure Automation Start/Stop VMs
# -----------------------------------------------------------------------------

# EventBridge rule to stop dev/staging ASG outside business hours
resource "aws_cloudwatch_event_rule" "stop_nonprod" {
  count               = var.environment != "prod" ? 1 : 0
  name                = "${var.project_name}-${var.environment}-stop-nonprod"
  description         = "Stop non-production ASG at 8 PM EST weekdays"
  schedule_expression = "cron(0 1 ? * MON-FRI *)" # 8 PM EST = 1 AM UTC next day

  tags = {
    Name = "${var.project_name}-${var.environment}-stop-schedule"
  }
}

resource "aws_cloudwatch_event_rule" "start_nonprod" {
  count               = var.environment != "prod" ? 1 : 0
  name                = "${var.project_name}-${var.environment}-start-nonprod"
  description         = "Start non-production ASG at 7 AM EST weekdays"
  schedule_expression = "cron(0 12 ? * MON-FRI *)" # 7 AM EST = 12 PM UTC

  tags = {
    Name = "${var.project_name}-${var.environment}-start-schedule"
  }
}

# Lambda function to control ASG capacity
resource "aws_lambda_function" "asg_scheduler" {
  count         = var.environment != "prod" ? 1 : 0
  function_name = "${var.project_name}-${var.environment}-asg-scheduler"
  role          = aws_iam_role.asg_scheduler[0].arn
  handler       = "index.handler"
  runtime       = "python3.11"
  timeout       = 30

  filename         = data.archive_file.asg_scheduler[0].output_path
  source_code_hash = data.archive_file.asg_scheduler[0].output_base64sha256

  environment {
    variables = {
      ASG_NAME = aws_autoscaling_group.app.name
    }
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-asg-scheduler"
  }
}

data "archive_file" "asg_scheduler" {
  count       = var.environment != "prod" ? 1 : 0
  type        = "zip"
  output_path = "${path.module}/lambda/asg_scheduler.zip"

  source {
    content  = <<-EOF
      import boto3
      import os

      def handler(event, context):
          asg_name = os.environ['ASG_NAME']
          action = event.get('action', 'stop')
          
          client = boto3.client('autoscaling')
          
          if action == 'stop':
              client.update_auto_scaling_group(
                  AutoScalingGroupName=asg_name,
                  MinSize=0,
                  DesiredCapacity=0
              )
              return {'status': 'stopped', 'asg': asg_name}
          elif action == 'start':
              client.update_auto_scaling_group(
                  AutoScalingGroupName=asg_name,
                  MinSize=2,
                  DesiredCapacity=2
              )
              return {'status': 'started', 'asg': asg_name}
          else:
              raise ValueError(f"Unknown action: {action}")
    EOF
    filename = "index.py"
  }
}

resource "aws_iam_role" "asg_scheduler" {
  count = var.environment != "prod" ? 1 : 0
  name  = "${var.project_name}-${var.environment}-asg-scheduler-role"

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
}

resource "aws_iam_role_policy" "asg_scheduler" {
  count = var.environment != "prod" ? 1 : 0
  name  = "${var.project_name}-${var.environment}-asg-scheduler-policy"
  role  = aws_iam_role.asg_scheduler[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "autoscaling:UpdateAutoScalingGroup",
          "autoscaling:DescribeAutoScalingGroups"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "arn:aws:logs:*:*:*"
      }
    ]
  })
}

resource "aws_cloudwatch_event_target" "stop_asg" {
  count     = var.environment != "prod" ? 1 : 0
  rule      = aws_cloudwatch_event_rule.stop_nonprod[0].name
  target_id = "StopASG"
  arn       = aws_lambda_function.asg_scheduler[0].arn

  input = jsonencode({
    action = "stop"
  })
}

resource "aws_cloudwatch_event_target" "start_asg" {
  count     = var.environment != "prod" ? 1 : 0
  rule      = aws_cloudwatch_event_rule.start_nonprod[0].name
  target_id = "StartASG"
  arn       = aws_lambda_function.asg_scheduler[0].arn

  input = jsonencode({
    action = "start"
  })
}

resource "aws_lambda_permission" "stop_asg" {
  count         = var.environment != "prod" ? 1 : 0
  statement_id  = "AllowEventBridgeStop"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.asg_scheduler[0].function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.stop_nonprod[0].arn
}

resource "aws_lambda_permission" "start_asg" {
  count         = var.environment != "prod" ? 1 : 0
  statement_id  = "AllowEventBridgeStart"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.asg_scheduler[0].function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.start_nonprod[0].arn
}
