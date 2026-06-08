# On-Premises → AWS Migration Runbook

**Dr. Tatianna Gilliam** | Cloud & AI Architect  
**Workload:** Enterprise ERP (Sage 100 class)  
**Target architecture:** [`three-tier-design.md`](../architecture/three-tier-design.md)

---

## Overview

This runbook describes the migration path from on-premises ERP infrastructure to the AWS three-tier architecture. It reflects three years of operating ERP on-premises — the migration is not theoretical.

**Migration strategy:** Replatform (lift-and-optimize) — same ERP application, optimized cloud infrastructure (Multi-AZ, ASG, managed RDS, ElastiCache).

---

## Phase 0: Assessment (Weeks 1–2)

### Inventory

| On-Prem Component | AWS Target | Notes |
|-------------------|------------|-------|
| Physical / VM web servers | ALB + EC2 ASG | Consolidate web tier behind load balancer |
| Application servers | EC2 ASG (private subnets) | Auto Scaling replaces manual capacity planning |
| SQL Server / PostgreSQL | RDS Multi-AZ | Managed backups, failover, patching |
| Session state (in-memory / local) | ElastiCache Redis | Externalize sessions — required for ASG |
| File shares (ERP exports, reports) | Amazon S3 + EFS | S3 for batch exports; EFS if POSIX required |
| DNS | Route 53 | Health check failover |
| Firewall / IPS | AWS WAF + Security Groups | Layered: WAF → SG → NACL |
| VPN to office | AWS Site-to-Site VPN or Direct Connect | Hybrid connectivity during transition |

### Dependency Mapping

1. Document all ERP integrations: WMS, EDI, banking, payroll, reporting tools
2. Identify connection strings, file paths, scheduled jobs, and batch windows
3. Map IP addresses and firewall rules to Security Group design
4. Run [`cost_estimator.py`](../scripts/cost_estimator.py) for CFO budget approval

---

## Phase 1: Foundation (Weeks 3–4)

### Deploy Infrastructure

```bash
cd infrastructure
terraform init
terraform plan -var="environment=staging" -var="certificate_arn=<ACM_ARN>"
terraform apply -var="environment=staging" -var="certificate_arn=<ACM_ARN>"
```

### Validation Checklist

- [ ] VPC with 3 AZs, 9 subnets, 3 NAT Gateways
- [ ] ALB health check returns 200 on `/health`
- [ ] ASG maintains minimum 2 instances across AZs
- [ ] RDS Multi-AZ failover tested (< 2 min)
- [ ] ElastiCache Redis reachable from app tier
- [ ] WAF Web ACL associated with ALB
- [ ] VPC Flow Logs flowing to CloudWatch
- [ ] Secrets Manager populated with DB and Redis credentials

---

## Phase 2: Data Migration (Weeks 5–6)

### Database Migration

**Tool:** AWS Database Migration Service (DMS) for ongoing replication, or native backup/restore for smaller databases.

| Step | Action |
|------|--------|
| 1 | Create RDS instance from Terraform |
| 2 | Configure DMS replication instance in private subnet |
| 3 | Full load + CDC from on-prem source |
| 4 | Validate row counts, checksums, and ERP-specific integrity checks |
| 5 | Schedule cutover during maintenance window |
| 6 | Update application connection strings to RDS endpoint via Secrets Manager |

**Azure equivalent:** Azure Database Migration Service — same full-load + CDC pattern.

### File Migration

| Source | Target | Tool |
|--------|--------|------|
| ERP batch exports | S3 `raw/` prefix | AWS DataSync or `aws s3 sync` |
| Shared report directories | EFS mount | DataSync |
| Archive / compliance files | S3 Glacier | S3 lifecycle policies |

---

## Phase 3: Application Migration (Weeks 7–8)

### Application Deployment

1. Package ERP application for Amazon Linux 2023 (or containerize for future ECS/EKS migration)
2. Configure session store to ElastiCache Redis endpoint (from Secrets Manager)
3. Configure database connection pool to RDS primary endpoint
4. Configure read-only connection pool to RDS read replica for reporting
5. Deploy via ASG launch template user data or CI/CD pipeline
6. Validate `/health` endpoint and ERP login workflow

### Session Migration

- On-prem sessions do not migrate — users re-authenticate after cutover
- Communicate maintenance window to business stakeholders
- Verify Redis session creation and TTL on first login post-cutover

---

## Phase 4: Cutover (Week 9)

### Cutover Sequence

| Time | Action |
|------|--------|
| T-24h | Final DMS sync validation; freeze on-prem ERP writes |
| T-4h | Stop on-prem ERP application services |
| T-2h | Final DMS sync; verify zero replication lag |
| T-1h | Update Route 53 DNS to ALB (lower TTL to 60s beforehand) |
| T-0 | Start AWS ERP application; validate login, order entry, inventory lookup |
| T+1h | Monitor CloudWatch dashboards — ALB 5xx, ASG capacity, RDS connections |
| T+4h | Go/no-go decision with business stakeholders |
| T+24h | Decommission on-prem application servers (keep DB for 7-day rollback) |
| T+7d | Decommission on-prem database after backup retention confirmed |

### Rollback Plan

- Route 53 failover to on-prem (if hybrid DNS maintained)
- On-prem database retained for 7 days post-cutover
- DMS reverse replication configured but not active unless rollback triggered

---

## Phase 5: Optimize (Weeks 10–12)

| Task | WAF Pillar |
|------|------------|
| Enable GuardDuty and CloudTrail | Security |
| Create CloudWatch dashboards and runbooks | Operational Excellence |
| Run chaos engineering drills (ASG, RDS, NAT) | Reliability |
| Review Compute Optimizer recommendations | Performance Efficiency |
| Purchase RIs for steady-state EC2 and RDS | Cost Optimization |
| Evaluate Graviton in staging | Performance + Sustainability |
| AWS Config rules for compliance drift | Operational Excellence + Security |

---

## Azure Migration Path (Alternative)

If the enterprise chooses Azure instead of AWS, the same ERP workload maps to:

| AWS | Azure |
|-----|-------|
| VPC three-tier | VNet three-tier |
| ALB + WAF | Application Gateway + WAF |
| EC2 ASG | VMSS |
| RDS Multi-AZ | Azure SQL zone-redundant |
| ElastiCache | Azure Cache for Redis |
| Route 53 | Azure DNS + Traffic Manager |

See [`azure-aws-mapping.md`](../architecture/azure-aws-mapping.md) for complete mapping. The migration phases are identical — only the IaC and service provisioning commands change.

---

## Related Documents

| Document | Purpose |
|----------|---------|
| [`three-tier-design.md`](../architecture/three-tier-design.md) | Target architecture |
| [`well-architected-review.md`](../architecture/well-architected-review.md) | Post-migration WAF assessment |
| [`design-decisions.md`](design-decisions.md) | ADRs for key choices |
| [`../scripts/health_check.py`](../scripts/health_check.py) | Post-cutover validation |
