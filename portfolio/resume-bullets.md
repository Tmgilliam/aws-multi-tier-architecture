# Resume Bullets — AWS Multi-Tier Architecture

**Dr. Tatianna Gilliam** | Cloud & AI Architect

Copy-ready bullets for resume, LinkedIn, and portfolio site.

---

## Primary Bullets

- Architected production-grade AWS three-tier ERP infrastructure (VPC, ALB, EC2 ASG, RDS Multi-AZ, ElastiCache, WAF) as first AWS portfolio project — extending AZ-305 Expert-level design judgment to AWS SAP-C02 territory

- Conducted full AWS Well-Architected Framework review across all six pillars with prioritized findings and remediation — same rigor applied to Azure WAF engagements in AZ-305 certified work

- Built deployable Terraform IaC for multi-AZ VPC (3 subnet tiers, per-AZ NAT Gateways), Auto Scaling application tier, RDS Multi-AZ with read replica, and WAF-protected ALB with security group layering

- Authored definitive Azure ↔ AWS service mapping reference covering 10 architecture categories — part of multi-cloud reference trilogy (Azure/AWS, Azure/GCP, GCP/AWS) for enterprise architect interviews

- Developed Python cost estimation tool modeling on-demand vs Reserved Instance pricing with per-service breakdown — FinOps conversation parallel to Azure Cost Governance project

---

## Supporting Bullets

- Designed ElastiCache Redis session externalization explicitly rejecting ALB sticky sessions as anti-pattern — enabling horizontal scaling and zero-downtime rolling deployments for ASG-backed ERP

- Documented on-premises → AWS migration runbook with phased cutover, DMS replication, and rollback plan — informed by three years operating ERP environments (Sage 100 class)

- Mapped every architecture component to Azure equivalent (ALB → App Gateway, RDS Multi-AZ → Azure SQL zone-redundant, IAM → Managed Identity) demonstrating multi-cloud architect fluency

- Defined chaos engineering test plan for ASG instance termination, RDS Multi-AZ failover (< 2 min RTO), and per-AZ NAT Gateway resilience validation

---

## Skills Tags

| Category | Skills |
|----------|--------|
| AWS | VPC, ALB, EC2 ASG, RDS Multi-AZ, ElastiCache, WAF, KMS, IAM, Route 53, CloudWatch, Secrets Manager |
| Architecture | Three-tier, Multi-AZ HA, Well-Architected Framework, Zero Trust networking |
| IaC | Terraform (AWS), Bicep (Azure) |
| Multi-cloud | Azure ↔ AWS mapping, Azure ↔ GCP mapping, platform-agnostic design |
| FinOps | Cost estimation, RI analysis, environment-based cost modeling |
| ERP | Sage 100, on-premises operations, cloud migration planning |

---

## Certification Context

| Certification | Relevance |
|---------------|-----------|
| AZ-305 (Azure Solutions Architect Expert) | Maps to SAP-C02 — same architect judgment |
| AZ-104 (Azure Administrator) | Operational foundation — transfers to AWS SysOps |
| AI-102 (Azure AI Engineer) | ML path — connects to MLS-C01 target |
| SAA-C03 (in progress) | Validates AWS foundational knowledge |
| SAP-C02 (target) | Formalizes AWS Professional architect credential |

---

## Interview Positioning

| Role Type | Lead With |
|-----------|-----------|
| Multi-cloud architect | Azure ↔ AWS mapping trilogy + this project |
| AWS-adjacent (Netflix, etc.) | Three-tier design + WAF review + Terraform |
| Google (competitive platforms) | Multi-cloud fluency + GCP pipeline partner project |
| Enterprise (hybrid estate) | ERP migration runbook + Azure landing zone reference |
| FinOps / cloud economics | cost_estimator.py + Azure Cost Governance |
