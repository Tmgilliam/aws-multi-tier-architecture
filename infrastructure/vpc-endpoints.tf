# VPC Endpoints — Private Connectivity to AWS Services
# NIST CSF: PR.AC-5 (Network integrity), PR.PT-4 (Communications protection)
# CIS AWS Foundations: 4.x (Networking)
# PCI-DSS: 1.2-1.3 (Firewall configuration), 4.1 (Encrypt transmission)
# ISO 27001: A.13.1 (Network security management)
# SOC 2: CC6.6 (Logical access boundaries)

# -----------------------------------------------------------------------------
# VPC Endpoints Security Group
# All endpoints use HTTPS (443) for API calls
# -----------------------------------------------------------------------------

resource "aws_security_group" "vpc_endpoints" {
  name        = "${var.project_name}-${var.environment}-vpc-endpoints-sg"
  description = "Security group for VPC endpoints"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "HTTPS from VPC"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = [aws_vpc.main.cidr_block]
  }

  egress {
    description = "All traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name      = "${var.project_name}-${var.environment}-vpc-endpoints-sg"
    Framework = "NIST-PR.AC-5,PCI-1.3,ISO-A.13.1"
  }
}

# -----------------------------------------------------------------------------
# Gateway Endpoints (Free - no hourly charges)
# -----------------------------------------------------------------------------

# S3 Gateway Endpoint
resource "aws_vpc_endpoint" "s3" {
  vpc_id            = aws_vpc.main.id
  service_name      = "com.amazonaws.${var.aws_region}.s3"
  vpc_endpoint_type = "Gateway"

  route_table_ids = concat(
    aws_route_table.private[*].id,
    [aws_route_table.public.id]
  )

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowAll"
        Effect    = "Allow"
        Principal = "*"
        Action    = "s3:*"
        Resource  = "*"
      }
    ]
  })

  tags = {
    Name      = "${var.project_name}-${var.environment}-s3-endpoint"
    Framework = "NIST-PR.PT-4,PCI-4.1,ISO-A.13.1"
  }
}

# DynamoDB Gateway Endpoint
resource "aws_vpc_endpoint" "dynamodb" {
  vpc_id            = aws_vpc.main.id
  service_name      = "com.amazonaws.${var.aws_region}.dynamodb"
  vpc_endpoint_type = "Gateway"

  route_table_ids = concat(
    aws_route_table.private[*].id,
    [aws_route_table.public.id]
  )

  tags = {
    Name      = "${var.project_name}-${var.environment}-dynamodb-endpoint"
    Framework = "NIST-PR.PT-4,PCI-4.1"
  }
}

# -----------------------------------------------------------------------------
# Interface Endpoints (Hourly charges apply)
# These keep traffic within AWS network, never traversing internet
# -----------------------------------------------------------------------------

# SSM Endpoints (Required for Session Manager)
resource "aws_vpc_endpoint" "ssm" {
  vpc_id              = aws_vpc.main.id
  service_name        = "com.amazonaws.${var.aws_region}.ssm"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.private[*].id
  security_group_ids  = [aws_security_group.vpc_endpoints.id]
  private_dns_enabled = true

  tags = {
    Name      = "${var.project_name}-${var.environment}-ssm-endpoint"
    Framework = "NIST-PR.AC-5,PCI-1.3,ISO-A.13.1"
  }
}

resource "aws_vpc_endpoint" "ssm_messages" {
  vpc_id              = aws_vpc.main.id
  service_name        = "com.amazonaws.${var.aws_region}.ssmmessages"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.private[*].id
  security_group_ids  = [aws_security_group.vpc_endpoints.id]
  private_dns_enabled = true

  tags = {
    Name      = "${var.project_name}-${var.environment}-ssmmessages-endpoint"
    Framework = "NIST-PR.AC-5,PCI-1.3"
  }
}

resource "aws_vpc_endpoint" "ec2_messages" {
  vpc_id              = aws_vpc.main.id
  service_name        = "com.amazonaws.${var.aws_region}.ec2messages"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.private[*].id
  security_group_ids  = [aws_security_group.vpc_endpoints.id]
  private_dns_enabled = true

  tags = {
    Name      = "${var.project_name}-${var.environment}-ec2messages-endpoint"
    Framework = "NIST-PR.AC-5,PCI-1.3"
  }
}

# Secrets Manager Endpoint
resource "aws_vpc_endpoint" "secretsmanager" {
  vpc_id              = aws_vpc.main.id
  service_name        = "com.amazonaws.${var.aws_region}.secretsmanager"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.private[*].id
  security_group_ids  = [aws_security_group.vpc_endpoints.id]
  private_dns_enabled = true

  tags = {
    Name      = "${var.project_name}-${var.environment}-secretsmanager-endpoint"
    Framework = "NIST-PR.DS-1,PCI-3.5,ISO-A.10.1"
  }
}

# KMS Endpoint
resource "aws_vpc_endpoint" "kms" {
  vpc_id              = aws_vpc.main.id
  service_name        = "com.amazonaws.${var.aws_region}.kms"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.private[*].id
  security_group_ids  = [aws_security_group.vpc_endpoints.id]
  private_dns_enabled = true

  tags = {
    Name      = "${var.project_name}-${var.environment}-kms-endpoint"
    Framework = "NIST-PR.DS-1,PCI-3.5,ISO-A.10.1"
  }
}

# CloudWatch Logs Endpoint
resource "aws_vpc_endpoint" "logs" {
  vpc_id              = aws_vpc.main.id
  service_name        = "com.amazonaws.${var.aws_region}.logs"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.private[*].id
  security_group_ids  = [aws_security_group.vpc_endpoints.id]
  private_dns_enabled = true

  tags = {
    Name      = "${var.project_name}-${var.environment}-logs-endpoint"
    Framework = "NIST-DE.AE-3,PCI-10.5,ISO-A.12.4"
  }
}

# CloudWatch Monitoring Endpoint
resource "aws_vpc_endpoint" "monitoring" {
  vpc_id              = aws_vpc.main.id
  service_name        = "com.amazonaws.${var.aws_region}.monitoring"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.private[*].id
  security_group_ids  = [aws_security_group.vpc_endpoints.id]
  private_dns_enabled = true

  tags = {
    Name      = "${var.project_name}-${var.environment}-monitoring-endpoint"
    Framework = "NIST-DE.AE-3,PCI-10.5"
  }
}

# EC2 Endpoint
resource "aws_vpc_endpoint" "ec2" {
  vpc_id              = aws_vpc.main.id
  service_name        = "com.amazonaws.${var.aws_region}.ec2"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.private[*].id
  security_group_ids  = [aws_security_group.vpc_endpoints.id]
  private_dns_enabled = true

  tags = {
    Name      = "${var.project_name}-${var.environment}-ec2-endpoint"
    Framework = "NIST-PR.AC-5,PCI-1.3"
  }
}

# ECR Endpoints (for container workloads)
resource "aws_vpc_endpoint" "ecr_api" {
  vpc_id              = aws_vpc.main.id
  service_name        = "com.amazonaws.${var.aws_region}.ecr.api"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.private[*].id
  security_group_ids  = [aws_security_group.vpc_endpoints.id]
  private_dns_enabled = true

  tags = {
    Name      = "${var.project_name}-${var.environment}-ecr-api-endpoint"
    Framework = "NIST-PR.AC-5,PCI-1.3"
  }
}

resource "aws_vpc_endpoint" "ecr_dkr" {
  vpc_id              = aws_vpc.main.id
  service_name        = "com.amazonaws.${var.aws_region}.ecr.dkr"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.private[*].id
  security_group_ids  = [aws_security_group.vpc_endpoints.id]
  private_dns_enabled = true

  tags = {
    Name      = "${var.project_name}-${var.environment}-ecr-dkr-endpoint"
    Framework = "NIST-PR.AC-5,PCI-1.3"
  }
}

# STS Endpoint (for IAM role assumption)
resource "aws_vpc_endpoint" "sts" {
  vpc_id              = aws_vpc.main.id
  service_name        = "com.amazonaws.${var.aws_region}.sts"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.private[*].id
  security_group_ids  = [aws_security_group.vpc_endpoints.id]
  private_dns_enabled = true

  tags = {
    Name      = "${var.project_name}-${var.environment}-sts-endpoint"
    Framework = "NIST-PR.AC-4,PCI-7.1,ISO-A.9.2"
  }
}

# RDS Endpoint (for RDS API calls)
resource "aws_vpc_endpoint" "rds" {
  vpc_id              = aws_vpc.main.id
  service_name        = "com.amazonaws.${var.aws_region}.rds"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.private[*].id
  security_group_ids  = [aws_security_group.vpc_endpoints.id]
  private_dns_enabled = true

  tags = {
    Name      = "${var.project_name}-${var.environment}-rds-endpoint"
    Framework = "NIST-PR.AC-5,PCI-1.3"
  }
}

# ElastiCache Endpoint
resource "aws_vpc_endpoint" "elasticache" {
  vpc_id              = aws_vpc.main.id
  service_name        = "com.amazonaws.${var.aws_region}.elasticache"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.private[*].id
  security_group_ids  = [aws_security_group.vpc_endpoints.id]
  private_dns_enabled = true

  tags = {
    Name      = "${var.project_name}-${var.environment}-elasticache-endpoint"
    Framework = "NIST-PR.AC-5,PCI-1.3"
  }
}

# -----------------------------------------------------------------------------
# Security Service Endpoints
# Keep security service traffic private
# -----------------------------------------------------------------------------

# GuardDuty Endpoint
resource "aws_vpc_endpoint" "guardduty" {
  vpc_id              = aws_vpc.main.id
  service_name        = "com.amazonaws.${var.aws_region}.guardduty-data"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.private[*].id
  security_group_ids  = [aws_security_group.vpc_endpoints.id]
  private_dns_enabled = true

  tags = {
    Name      = "${var.project_name}-${var.environment}-guardduty-endpoint"
    Framework = "NIST-DE.CM-1,ISO-A.12.6"
  }
}

# Inspector Endpoint
resource "aws_vpc_endpoint" "inspector" {
  vpc_id              = aws_vpc.main.id
  service_name        = "com.amazonaws.${var.aws_region}.inspector2"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.private[*].id
  security_group_ids  = [aws_security_group.vpc_endpoints.id]
  private_dns_enabled = true

  tags = {
    Name      = "${var.project_name}-${var.environment}-inspector-endpoint"
    Framework = "NIST-ID.RA-1,PCI-11.2"
  }
}

# -----------------------------------------------------------------------------
# Backup Endpoint
# -----------------------------------------------------------------------------

resource "aws_vpc_endpoint" "backup" {
  vpc_id              = aws_vpc.main.id
  service_name        = "com.amazonaws.${var.aws_region}.backup"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.private[*].id
  security_group_ids  = [aws_security_group.vpc_endpoints.id]
  private_dns_enabled = true

  tags = {
    Name      = "${var.project_name}-${var.environment}-backup-endpoint"
    Framework = "NIST-PR.IP-4,ISO-A.12.3"
  }
}

# -----------------------------------------------------------------------------
# X-Ray Endpoint (for distributed tracing)
# -----------------------------------------------------------------------------

resource "aws_vpc_endpoint" "xray" {
  vpc_id              = aws_vpc.main.id
  service_name        = "com.amazonaws.${var.aws_region}.xray"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.private[*].id
  security_group_ids  = [aws_security_group.vpc_endpoints.id]
  private_dns_enabled = true

  tags = {
    Name      = "${var.project_name}-${var.environment}-xray-endpoint"
    Framework = "NIST-DE.AE-3"
  }
}

# -----------------------------------------------------------------------------
# Lambda Endpoint (if using Lambda in VPC)
# -----------------------------------------------------------------------------

resource "aws_vpc_endpoint" "lambda" {
  vpc_id              = aws_vpc.main.id
  service_name        = "com.amazonaws.${var.aws_region}.lambda"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.private[*].id
  security_group_ids  = [aws_security_group.vpc_endpoints.id]
  private_dns_enabled = true

  tags = {
    Name      = "${var.project_name}-${var.environment}-lambda-endpoint"
    Framework = "NIST-PR.AC-5,PCI-1.3"
  }
}

# -----------------------------------------------------------------------------
# SNS Endpoint
# -----------------------------------------------------------------------------

resource "aws_vpc_endpoint" "sns" {
  vpc_id              = aws_vpc.main.id
  service_name        = "com.amazonaws.${var.aws_region}.sns"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.private[*].id
  security_group_ids  = [aws_security_group.vpc_endpoints.id]
  private_dns_enabled = true

  tags = {
    Name      = "${var.project_name}-${var.environment}-sns-endpoint"
    Framework = "NIST-RS.CO-2"
  }
}

# -----------------------------------------------------------------------------
# SQS Endpoint
# -----------------------------------------------------------------------------

resource "aws_vpc_endpoint" "sqs" {
  vpc_id              = aws_vpc.main.id
  service_name        = "com.amazonaws.${var.aws_region}.sqs"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.private[*].id
  security_group_ids  = [aws_security_group.vpc_endpoints.id]
  private_dns_enabled = true

  tags = {
    Name      = "${var.project_name}-${var.environment}-sqs-endpoint"
    Framework = "NIST-PR.AC-5,PCI-1.3"
  }
}
