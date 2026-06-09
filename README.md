# AWS Multi-Tier Architecture + Well-Architected Review

**Dr. Tatianna Gilliam** | Cloud & AI Architect | AZ-305 | AI-102 | AZ-104

> **Public repo:** [github.com/Tmgilliam/aws-multi-tier-architecture](https://github.com/Tmgilliam/aws-multi-tier-architecture)  
> **Monorepo copy:** [MTP-Projects/aws-multi-tier-architecture](https://github.com/Tmgilliam/MTP-Projects/tree/main/aws-multi-tier-architecture)

First AWS portfolio project — production-grade three-tier architecture for enterprise ERP, with full Well-Architected Framework review and Azure ↔ AWS service mapping throughout.

---

## What This Project Proves

| Capability | Evidence |
|------------|----------|
| AWS architecture (first project) | Three-tier VPC, ALB, ASG, RDS Multi-AZ, ElastiCache, WAF |
| Well-Architected Framework | Six-pillar review with findings and remediation |
| Multi-cloud fluency | Azure equivalent documented for every component |
| Infrastructure as Code | Deployable Terraform (networking, compute, database, security) |
| FinOps thinking | Python cost estimator with RI analysis |
| ERP operational context | Three years on-premises ERP experience informs design |

**Certification path:** SAA-C03 → SAP-C02 → MLS-C01  
**Azure mapping:** AZ-305 design thinking → SAP-C02 service vocabulary

---

## Project Structure

```
aws-multi-tier-architecture/
├── README.md
├── architecture/
│   ├── three-tier-design.md         # Core architecture doc
│   ├── well-architected-review.md   # Six-pillar WAF review
│   └── azure-aws-mapping.md         # Service equivalence reference
├── infrastructure/
│   ├── main.tf                      # Terraform root
│   ├── networking.tf                # VPC, subnets, SGs, NAT, Flow Logs
│   ├── compute.tf                   # EC2, Auto Scaling, ALB
│   ├── database.tf                  # RDS, ElastiCache
│   ├── security.tf                  # IAM, KMS, WAF
│   ├── variables.tf
│   └── outputs.tf
├── scripts/
│   ├── health_check.py              # Application health check
│   └── cost_estimator.py            # Monthly cost model
├── docs/
│   ├── design-decisions.md
│   └── migration-from-on-prem.md    # On-prem → AWS runbook
└── portfolio/
    ├── case-study.md
    ├── interview-talk-track.md
    └── resume-bullets.md
```

---

## Quick Start

### Cost Estimation

```bash
python scripts/cost_estimator.py
python scripts/cost_estimator.py --environment prod --use-reserved-instances
python scripts/cost_estimator.py --num-app-instances 4 --instance-type t3.large
```

### Health Check

```bash
python scripts/health_check.py --url http://<alb-dns>/health --checks 3
```

### Terraform Deployment

```bash
cd infrastructure
terraform init
terraform plan -var="environment=staging" -var="certificate_arn=<ACM_ARN>"
terraform apply -var="environment=staging" -var="certificate_arn=<ACM_ARN>"
```

For dev without ACM certificate, omit `certificate_arn` — ALB serves HTTP on port 80.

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

## Owner

**Dr. Tatianna Gilliam** — Cloud & AI Architect  
Azure Expert (AZ-305) extending to AWS certification path  
Enterprise ERP operations: 3 years on-premises, cloud migration architecture
