# AWS Multi-Tier Architecture + Well-Architected Review

**Dr. Tatianna Gilliam** | Cloud & AI Architect | AZ-305 | AI-102 | AZ-104

> **Public repo:** [github.com/Tmgilliam/aws-multi-tier-architecture](https://github.com/Tmgilliam/aws-multi-tier-architecture)  
> **Monorepo copy:** [MTP-Projects/aws-multi-tier-architecture](https://github.com/Tmgilliam/MTP-Projects/tree/main/aws-multi-tier-architecture)

Production-grade, enterprise-ready three-tier AWS architecture for enterprise ERP workloads. Features comprehensive security controls, observability, chaos engineering, and GitOps CI/CD — with Azure ↔ AWS service mapping throughout.

---

## Enterprise Features

| Category | Implementation | Status |
|----------|---------------|--------|
| **Security Baseline** | GuardDuty, CloudTrail, Security Hub, AWS Config | ✅ |
| **Observability** | CloudWatch dashboards, X-Ray, composite alarms | ✅ |
| **FinOps** | Budgets, Cost Anomaly Detection, non-prod scheduling | ✅ |
| **CI/CD** | GitHub Actions with drift detection, Infracost | ✅ |
| **Chaos Engineering** | AWS FIS experiments (instance termination, CPU stress, failover) | ✅ |
| **Backup & DR** | AWS Backup with cross-region replication | ✅ |
| **Secret Rotation** | Secrets Manager automatic rotation for RDS/Redis | ✅ |
| **Infrastructure Testing** | Terratest + integration smoke tests | ✅ |
| **Runbooks** | Incident response procedures | ✅ |

---

## What This Project Proves

| Capability | Evidence |
|------------|----------|
| Enterprise AWS architecture | Three-tier VPC, ALB, ASG, RDS Multi-AZ, ElastiCache, WAF |
| Security posture automation | GuardDuty + CloudTrail + Security Hub + Config rules |
| Well-Architected Framework | Six-pillar review with findings and remediation |
| Multi-cloud fluency | Azure equivalent documented for every component |
| Infrastructure as Code | Modular Terraform with CI/CD pipeline |
| Chaos engineering | AWS FIS experiments for resilience validation |
| FinOps thinking | Budgets, cost anomaly detection, RI analysis |
| Operational excellence | CloudWatch dashboards, alarms, runbooks |

**Certification path:** SAA-C03 → SAP-C02 → MLS-C01  
**Azure mapping:** AZ-305 design thinking → SAP-C02 service vocabulary

---

## Project Structure

```
aws-multi-tier-architecture/
├── README.md
├── architecture/
│   ├── three-tier-design.md         # Core architecture documentation
│   ├── well-architected-review.md   # Six-pillar WAF review
│   └── azure-aws-mapping.md         # Service equivalence reference
├── infrastructure/
│   ├── main.tf                      # Terraform root module
│   ├── backend.tf                   # Remote state configuration
│   ├── networking.tf                # VPC, subnets, NAT, route tables
│   ├── compute.tf                   # EC2, ASG, ALB, target groups
│   ├── database.tf                  # RDS Multi-AZ, ElastiCache Redis
│   ├── security.tf                  # IAM, KMS, WAF
│   ├── security-baseline.tf         # GuardDuty, CloudTrail, Security Hub, Config
│   ├── observability.tf             # CloudWatch dashboards, alarms, X-Ray
│   ├── finops.tf                    # Budgets, Cost Anomaly Detection
│   ├── chaos-engineering.tf         # AWS FIS experiments
│   ├── secrets-rotation.tf          # Secrets Manager rotation, AWS Backup
│   ├── variables.tf                 # Input variables
│   ├── outputs.tf                   # Output values
│   ├── modules/                     # Reusable Terraform modules
│   │   └── networking/
│   └── environments/                # Environment-specific configurations
│       ├── dev/terraform.tfvars
│       ├── staging/terraform.tfvars
│       └── prod/terraform.tfvars
├── .github/workflows/
│   ├── terraform.yml                # CI/CD pipeline
│   └── terraform-drift.yml          # Daily drift detection
├── scripts/
│   ├── bootstrap-backend.sh         # Terraform backend setup
│   ├── health_check.py              # Application health check
│   └── cost_estimator.py            # Monthly cost model
├── tests/
│   ├── unit/terraform_test.go       # Terratest unit tests
│   └── integration/smoke_test.py    # Post-deployment validation
├── diagrams/
│   ├── architecture.py              # Diagrams as code
│   └── requirements.txt
├── docs/
│   ├── design-decisions.md          # Architecture Decision Records
│   ├── migration-from-on-prem.md    # Migration runbook
│   └── runbooks/                    # Operational procedures
│       ├── README.md
│       ├── rds-failover.md
│       ├── asg-recovery.md
│       └── security-incident.md
└── portfolio/
    ├── case-study.md
    ├── interview-talk-track.md
    └── resume-bullets.md
```

---

## Quick Start

### Prerequisites

- AWS CLI configured with appropriate credentials
- Terraform >= 1.5.0
- Python 3.9+ (for scripts and tests)
- Go 1.21+ (for Terratest)

### 1. Bootstrap Remote State

```bash
# Create S3 bucket and DynamoDB table for Terraform state
./scripts/bootstrap-backend.sh
```

### 2. Deploy Infrastructure

```bash
cd infrastructure

# Initialize Terraform
terraform init

# Plan deployment (staging)
terraform plan -var-file=environments/staging/terraform.tfvars

# Apply (staging)
terraform apply -var-file=environments/staging/terraform.tfvars

# For production
terraform plan -var-file=environments/prod/terraform.tfvars
terraform apply -var-file=environments/prod/terraform.tfvars
```

### 3. Run Tests

```bash
# Terraform validation
cd infrastructure && terraform validate

# Integration smoke tests (after deployment)
python tests/integration/smoke_test.py --alb-dns $(terraform output -raw alb_dns_name)

# Terratest (requires Go)
cd tests && go test -v -timeout 30m ./unit/...
```

### 4. Generate Architecture Diagrams

```bash
pip install -r diagrams/requirements.txt
python diagrams/architecture.py
# Outputs: diagrams/*.png
```

---

## Architecture Summary

| Tier | AWS Services | Azure Equivalent |
|------|-------------|------------------|
| Presentation | ALB, WAF, Route 53, CloudFront (optional) | App Gateway, Azure WAF, Azure DNS, CDN |
| Application | EC2 ASG, ElastiCache Redis | VMSS, Azure Cache for Redis |
| Database | RDS Multi-AZ, Read Replica | Azure SQL zone-redundant HA |
| Network | VPC (3 AZ, 3 subnet tiers), NAT per AZ | VNet, NAT Gateway per AZ |
| Security | KMS, IAM, WAF, Secrets Manager | Key Vault, Managed Identity, Azure WAF |

---

## Security Controls

| Control | AWS Service | Status |
|---------|------------|--------|
| Threat Detection | GuardDuty | ✅ Enabled |
| API Audit Logging | CloudTrail (multi-region, S3 + CloudWatch) | ✅ Enabled |
| Security Posture | Security Hub (CIS, AWS Foundational, PCI-DSS) | ✅ Enabled |
| Compliance Monitoring | AWS Config (10+ managed rules) | ✅ Enabled |
| Encryption at Rest | KMS CMK | ✅ All data encrypted |
| Encryption in Transit | TLS 1.2+ | ✅ ALB, RDS, Redis |
| Secret Rotation | Secrets Manager (30-day rotation) | ✅ Automated |
| WAF | OWASP rules, rate limiting, IP reputation | ✅ On ALB |

---

## Observability

### CloudWatch Dashboard — Golden Signals

- **Latency:** ALB p50/p95/p99 response time
- **Traffic:** Request count, HTTP status codes
- **Errors:** 5XX error rate, unhealthy hosts
- **Saturation:** CPU, memory, DB connections

### Alarms

| Alarm | Threshold | Action |
|-------|-----------|--------|
| ALB 5XX Errors | > 10 in 60s | SNS alert |
| ALB Latency p95 | > 2s | SNS alert |
| Unhealthy Hosts | > 0 | SNS alert |
| RDS CPU | > 80% | SNS alert |
| RDS Connections | > 150 | SNS alert |
| Redis Memory | > 80% | SNS alert |
| Root Account Usage | Any | SNS alert (critical) |
| IAM Policy Changes | Any | SNS alert |

---

## Chaos Engineering

| Experiment | Purpose | Risk |
|------------|---------|------|
| Instance Termination | Validate ASG self-healing | Medium |
| CPU Stress | Validate auto-scaling triggers | Low |
| Network Latency | Validate timeout handling | Medium |
| RDS Failover | Validate Multi-AZ failover | High |
| Redis Failover | Validate session continuity | High |
| AZ Outage | Validate multi-AZ resilience | High |

Run experiments (staging only):

```bash
aws fis start-experiment \
  --experiment-template-id <template-id>
```

---

## CI/CD Pipeline

| Stage | Actions |
|-------|---------|
| Validate | `terraform fmt`, `terraform validate` |
| Security | tfsec scan, SARIF upload |
| Plan | `terraform plan`, PR comment |
| Cost | Infracost estimate |
| Apply | `terraform apply` (staging auto, prod manual) |
| Test | Smoke tests post-deployment |
| Drift | Daily scheduled drift detection |

---

## Cost Estimation

```bash
# Basic estimate
python scripts/cost_estimator.py

# With Reserved Instances
python scripts/cost_estimator.py --environment prod --use-reserved-instances

# Custom configuration
python scripts/cost_estimator.py --num-app-instances 4 --instance-type t3.large
```

---

## Multi-Cloud Reference Library (Trilogy)

| Document | Project |
|----------|---------|
| Azure ↔ AWS (this project) | `architecture/azure-aws-mapping.md` |
| Azure ↔ GCP | [GCP Enterprise Data Pipeline](../gcp-enterprise-data-pipeline/docs/multi-cloud-comparison.md) |
| GCP ↔ AWS | Cross-referenced in both projects |

---

## Related MTP Projects

| Project | Connection |
|---------|------------|
| [Azure Landing Zone Reference](../azure-landing-zone-reference/) | Azure equivalent enterprise architecture |
| [Azure Cost Governance](../azure-cost-governance/) | FinOps patterns parallel to cost_estimator.py |
| [GCP Enterprise Data Pipeline](../gcp-enterprise-data-pipeline/) | Multi-cloud trilogy partner |
| [ERP Cloud Integration](../erp-cloud-integration/) | ERP integration patterns |

---

## Operational Runbooks

| Runbook | Scenario |
|---------|----------|
| [RDS Failover](docs/runbooks/rds-failover.md) | Multi-AZ failover testing and recovery |
| [ASG Recovery](docs/runbooks/asg-recovery.md) | Instance failures and self-healing |
| [Security Incident](docs/runbooks/security-incident.md) | GuardDuty findings and response |

---

## Owner

**Dr. Tatianna Gilliam** — Cloud & AI Architect  
Azure Expert (AZ-305) extending to AWS certification path  
Enterprise ERP operations: 3 years on-premises, cloud migration architecture
