# Case Study: AWS Multi-Tier ERP Architecture

**Dr. Tatianna Gilliam** | Cloud & AI Architect | AZ-305 | AI-102 | AZ-104

---

## The Challenge

Dr. Gilliam holds Azure Solutions Architect Expert (AZ-305) and has designed enterprise landing zones, security baselines, and cost governance programs on Azure. She has operated ERP environments on-premises for three years — Sage 100, warehouse management, manufacturing integrations.

The gap: no AWS portfolio evidence. Target roles at Netflix (AWS-native), Google (competitive platform fluency), and multi-cloud enterprises require proof of AWS architecture capability — not just Azure certification claims.

**The question this project answers:** Can an Azure Expert architect production-grade AWS infrastructure with the same rigor applied to AZ-305 engagements?

---

## The Approach

Design a three-tier AWS architecture for the same ERP workload class operated on-premises — not a toy application, but enterprise HA with Multi-AZ, WAF review, and honest gap documentation.

**Dual purpose:**

1. **Prove AWS architecture capability** — deployable Terraform, six-pillar WAF review, cost modeling
2. **Demonstrate multi-cloud fluency** — Azure equivalent documented for every component, mapping reference for interview use

**Design philosophy:** The Well-Architected Framework is the same conversation on both platforms. AZ-305 maps to SAP-C02. Azure WAF maps to AWS WAF. The service vocabulary transfers in days; the engineering judgment does not.

---

## Architecture Delivered

### Network (Three-Tier VPC)

- `/16` VPC across 3 Availability Zones
- Public subnets: ALB, NAT Gateways (one per AZ)
- Private subnets: EC2 Auto Scaling Group, ElastiCache
- Isolated subnets: RDS Multi-AZ — no internet route
- VPC Flow Logs to CloudWatch

### Presentation Tier

- Application Load Balancer with HTTPS termination and HTTP redirect
- AWS WAF: OWASP managed rules, rate limiting, IP reputation
- Route 53 health check failover (documented)
- CloudFront deferred with documented trigger criteria

### Application Tier

- EC2 ASG: min 2, desired 2, max 10 across 3 AZs
- CPU-based scaling (70% out, 30% in, 300s cooldown)
- ElastiCache Redis for session state — sticky sessions explicitly rejected as anti-pattern
- IAM instance profiles — no static credentials

### Database Tier

- RDS PostgreSQL Multi-AZ with read replica for reporting
- KMS encryption, 7-day backups, PITR
- ERP-tuned parameter group (connection limits, statement timeout)
- ElastiCache for query result caching

---

## Well-Architected Review

Full six-pillar assessment with honest findings:

| Pillar | Status | Key Gap |
|--------|--------|---------|
| Operational Excellence | Partial | Dashboards, runbooks, Config rules |
| Security | Partial | GuardDuty, CloudTrail |
| Reliability | Partial | Chaos testing not yet performed |
| Performance Efficiency | Good baseline | Compute Optimizer, Graviton eval |
| Cost Optimization | Partial | No RI coverage yet |
| Sustainability | Awareness | Carbon tracking, Graviton |

The review does not present architecture as finished — it presents WAF-reviewed design with prioritized remediation, matching AZ-305 engagement rigor.

---

## FinOps Tooling

`cost_estimator.py` models monthly spend with per-service breakdown:

- EC2 on-demand vs 1-year RI comparison
- RDS Multi-AZ, ElastiCache, ALB, NAT Gateway, WAF, data transfer
- Environment profiles (dev/staging/prod)
- Annual savings and RI break-even analysis

Production estimate: ~$450–550/month (2x t3.medium, db.t3.medium Multi-AZ, 3 NAT Gateways).

---

## Multi-Cloud Reference

`azure-aws-mapping.md` covers 10 service categories with three-column mapping (Category | Azure | AWS | Key Difference). Part 1 of a trilogy with GCP Enterprise Data Pipeline (Azure ↔ GCP) and cross-references (GCP ↔ AWS).

---

## Outcomes

| Outcome | Evidence |
|---------|----------|
| First AWS portfolio project | Complete folder structure, deployable Terraform |
| WAF review at AZ-305 rigor | Six pillars, findings, remediation, Azure comparison |
| Interview-ready talk tracks | Three versions for different interviewer contexts |
| Migration runbook | On-prem → AWS phased approach from ERP operations experience |
| Cost conversation ready | CFO-level cost estimator with RI analysis |

---

## What's Next

1. SAA-C03 certification to validate foundational AWS knowledge
2. SAP-C02 to formalize the AZ-305 → AWS Professional mapping
3. Deploy to AWS staging account and execute chaos engineering drills
4. Enable GuardDuty, CloudTrail, and AWS Config (WAF remediation)
5. Cross-region DR plan (Phase 2)

---

## Related Documents

- [`interview-talk-track.md`](interview-talk-track.md) — Three interview versions
- [`resume-bullets.md`](resume-bullets.md) — LinkedIn/resume language
- [`../architecture/three-tier-design.md`](../architecture/three-tier-design.md) — Full architecture
- [`../architecture/well-architected-review.md`](../architecture/well-architected-review.md) — WAF review
