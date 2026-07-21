# Certificate Management — AWS Certificate Manager
# NIST CSF: PR.DS-2 (Data in transit protection), PR.DS-5 (Cryptographic controls)
# CIS AWS Foundations: Related to encryption requirements
# PCI-DSS: 4.1 (Use strong cryptography for transmission)
# ISO 27001: A.10.1.1 (Cryptographic controls policy), A.13.2.3 (Electronic messaging)
# SOC 2: CC6.7 (Encryption of data in transit)

# -----------------------------------------------------------------------------
# AWS Certificate Manager — TLS Certificate
# Azure equivalent: Azure Key Vault Certificates, App Service Certificates
# -----------------------------------------------------------------------------

# ACM Certificate for ALB (requires domain validation)
resource "aws_acm_certificate" "main" {
  count             = var.domain_name != "" ? 1 : 0
  domain_name       = var.domain_name
  validation_method = "DNS"

  subject_alternative_names = [
    "*.${var.domain_name}"
  ]

  lifecycle {
    create_before_destroy = true
  }

  tags = {
    Name        = "${var.project_name}-${var.environment}-cert"
    Environment = var.environment
    Framework   = "NIST-PR.DS-2,PCI-4.1,ISO-A.10.1"
  }
}

# Certificate validation (requires Route53 hosted zone)
resource "aws_acm_certificate_validation" "main" {
  count                   = var.domain_name != "" && var.route53_zone_id != "" ? 1 : 0
  certificate_arn         = aws_acm_certificate.main[0].arn
  validation_record_fqdns = [for record in aws_route53_record.cert_validation : record.fqdn]
}

# Route53 DNS validation records
resource "aws_route53_record" "cert_validation" {
  for_each = var.domain_name != "" && var.route53_zone_id != "" ? {
    for dvo in aws_acm_certificate.main[0].domain_validation_options : dvo.domain_name => {
      name   = dvo.resource_record_name
      record = dvo.resource_record_value
      type   = dvo.resource_record_type
    }
  } : {}

  allow_overwrite = true
  name            = each.value.name
  records         = [each.value.record]
  ttl             = 60
  type            = each.value.type
  zone_id         = var.route53_zone_id
}

# -----------------------------------------------------------------------------
# Certificate Expiration Monitoring
# Alerts before certificate expires
# -----------------------------------------------------------------------------

resource "aws_cloudwatch_metric_alarm" "cert_expiry" {
  count               = var.domain_name != "" ? 1 : 0
  alarm_name          = "${var.project_name}-${var.environment}-cert-expiry"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = 1
  metric_name         = "DaysToExpiry"
  namespace           = "AWS/CertificateManager"
  period              = 86400
  statistic           = "Minimum"
  threshold           = 30
  alarm_description   = "ACM certificate expires in less than 30 days"

  dimensions = {
    CertificateArn = aws_acm_certificate.main[0].arn
  }

  alarm_actions = [aws_sns_topic.security_alerts.arn]

  tags = {
    Name      = "${var.project_name}-${var.environment}-cert-expiry-alarm"
    Framework = "NIST-PR.DS-2,PCI-4.1"
  }
}

# -----------------------------------------------------------------------------
# ALB HTTPS Listener with ACM Certificate
# -----------------------------------------------------------------------------

resource "aws_lb_listener" "https" {
  count             = var.domain_name != "" ? 1 : 0
  load_balancer_arn = aws_lb.main.arn
  port              = "443"
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06"
  certificate_arn   = aws_acm_certificate.main[0].arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app.arn
  }

  depends_on = [aws_acm_certificate_validation.main]

  tags = {
    Name      = "${var.project_name}-${var.environment}-https-listener"
    Framework = "NIST-PR.DS-2,PCI-4.1,ISO-A.10.1"
  }
}

# HTTP to HTTPS redirect
resource "aws_lb_listener_rule" "http_redirect" {
  count        = var.domain_name != "" ? 1 : 0
  listener_arn = aws_lb_listener.http.arn
  priority     = 1

  action {
    type = "redirect"

    redirect {
      port        = "443"
      protocol    = "HTTPS"
      status_code = "HTTP_301"
    }
  }

  condition {
    path_pattern {
      values = ["/*"]
    }
  }

  tags = {
    Name      = "${var.project_name}-${var.environment}-http-redirect"
    Framework = "NIST-PR.DS-2,PCI-4.1"
  }
}

# -----------------------------------------------------------------------------
# Private Certificate Authority (for internal services)
# ISO 27001: A.10.1.2 (Key management)
# PCI-DSS: 4.1 (Internal encryption)
# -----------------------------------------------------------------------------

resource "aws_acmpca_certificate_authority" "internal" {
  count = var.enable_private_ca ? 1 : 0

  type = "ROOT"

  certificate_authority_configuration {
    key_algorithm     = "RSA_4096"
    signing_algorithm = "SHA512WITHRSA"

    subject {
      common_name         = "${var.project_name}-${var.environment}-internal-ca"
      organization        = var.organization_name
      organizational_unit = "Engineering"
      country             = "US"
      state               = "California"
    }
  }

  revocation_configuration {
    crl_configuration {
      enabled            = true
      expiration_in_days = 7
      s3_bucket_name     = aws_s3_bucket.crl[0].id
      s3_object_acl      = "BUCKET_OWNER_FULL_CONTROL"
    }
  }

  permanent_deletion_time_in_days = var.environment == "prod" ? 30 : 7

  tags = {
    Name      = "${var.project_name}-${var.environment}-internal-ca"
    Framework = "NIST-PR.DS-2,PCI-4.1,ISO-A.10.1.2"
  }
}

# CRL Distribution S3 Bucket
resource "aws_s3_bucket" "crl" {
  count  = var.enable_private_ca ? 1 : 0
  bucket = "${var.project_name}-${var.environment}-crl-${data.aws_caller_identity.current.account_id}"

  tags = {
    Name = "${var.project_name}-${var.environment}-crl"
  }
}

resource "aws_s3_bucket_versioning" "crl" {
  count  = var.enable_private_ca ? 1 : 0
  bucket = aws_s3_bucket.crl[0].id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "crl" {
  count  = var.enable_private_ca ? 1 : 0
  bucket = aws_s3_bucket.crl[0].id

  block_public_acls       = false
  block_public_policy     = false
  ignore_public_acls      = false
  restrict_public_buckets = false
}

resource "aws_s3_bucket_policy" "crl" {
  count  = var.enable_private_ca ? 1 : 0
  bucket = aws_s3_bucket.crl[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowACMPCAWrite"
        Effect = "Allow"
        Principal = {
          Service = "acm-pca.amazonaws.com"
        }
        Action = [
          "s3:PutObject",
          "s3:PutObjectAcl",
          "s3:GetBucketAcl",
          "s3:GetBucketLocation"
        ]
        Resource = [
          aws_s3_bucket.crl[0].arn,
          "${aws_s3_bucket.crl[0].arn}/*"
        ]
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      },
      {
        Sid       = "AllowPublicCRLRead"
        Effect    = "Allow"
        Principal = "*"
        Action    = "s3:GetObject"
        Resource  = "${aws_s3_bucket.crl[0].arn}/*"
      }
    ]
  })
}

# -----------------------------------------------------------------------------
# TLS Policy Enforcement via Config Rule
# -----------------------------------------------------------------------------

resource "aws_config_config_rule" "alb_https_only" {
  name = "${var.project_name}-${var.environment}-alb-https-only"

  source {
    owner             = "AWS"
    source_identifier = "ALB_HTTP_TO_HTTPS_REDIRECTION_CHECK"
  }

  depends_on = [aws_config_configuration_recorder_status.main]

  tags = {
    Name      = "${var.project_name}-${var.environment}-alb-https-check"
    Framework = "NIST-PR.DS-2,PCI-4.1,ISO-A.10.1"
  }
}

resource "aws_config_config_rule" "elb_tls_https_listeners_only" {
  name = "${var.project_name}-${var.environment}-elb-tls-listeners"

  source {
    owner             = "AWS"
    source_identifier = "ELB_TLS_HTTPS_LISTENERS_ONLY"
  }

  depends_on = [aws_config_configuration_recorder_status.main]

  tags = {
    Name      = "${var.project_name}-${var.environment}-elb-tls-check"
    Framework = "NIST-PR.DS-2,PCI-4.1"
  }
}

resource "aws_config_config_rule" "acm_certificate_expiration" {
  name = "${var.project_name}-${var.environment}-acm-cert-expiry"

  source {
    owner             = "AWS"
    source_identifier = "ACM_CERTIFICATE_EXPIRATION_CHECK"
  }

  input_parameters = jsonencode({
    daysToExpiration = 30
  })

  depends_on = [aws_config_configuration_recorder_status.main]

  tags = {
    Name      = "${var.project_name}-${var.environment}-acm-expiry-check"
    Framework = "NIST-PR.DS-2,PCI-4.1,ISO-A.10.1"
  }
}

# -----------------------------------------------------------------------------
# Variables for Certificate Management
# -----------------------------------------------------------------------------

variable "domain_name" {
  description = "Domain name for ACM certificate (leave empty to skip)"
  type        = string
  default     = ""
}

variable "route53_zone_id" {
  description = "Route53 hosted zone ID for DNS validation"
  type        = string
  default     = ""
}

variable "enable_private_ca" {
  description = "Enable AWS Private CA for internal certificates"
  type        = bool
  default     = false
}

variable "organization_name" {
  description = "Organization name for Private CA subject"
  type        = string
  default     = "Enterprise Organization"
}
