# AWS Well-Architected Framework Review

**Dr. Tatianna Gilliam** | Cloud & AI Architect | AZ-305 | AI-102 | AZ-104  
**Architecture under review:** Three-tier ERP on AWS ([`three-tier-design.md`](three-tier-design.md))  
**Review date:** June 2026  
**Reviewer perspective:** Azure Solutions Architect Expert extending WAF discipline to AWS

---

## Review Scope

This document evaluates the three-tier ERP architecture against all **six pillars** of the AWS Well-Architected Framework (WAF). It mirrors the Azure Well-Architected Review process used in AZ-305 engagements — same engineering judgment, AWS vocabulary.

**Workload:** Enterprise ERP (PostgreSQL/SQL Server backend, Java/.NET application tier, web presentation via ALB)

---

## Pillar 1: Operational Excellence

> *Run and monitor systems to deliver business value and continually improve supporting processes and procedures.*

### Strengths

| Control | Implementation |
|---------|----------------|
| Infrastructure as Code | Full Terraform module set — VPC, compute, database, security |
| Health checks | ALB target group `/health` endpoint; ASG uses ELB health check type |
| Auto Scaling | CPU-based scale out/in with cooldown — responds to ERP batch peaks |
| Tagging strategy | Environment, project, owner tags on all resources |
| VPC Flow Logs | Network traffic visibility for troubleshooting |

### Findings

| ID | Finding | Severity | Impact |
|----|---------|----------|--------|
| OE-01 | No CloudWatch dashboards defined for ERP golden signals (latency, error rate, CPU, DB connections) | Medium | Operators lack single-pane visibility during incidents |
| OE-02 | Runbooks not documented for common failure scenarios (RDS failover, ASG instance replacement, NAT Gateway failure) | Medium | Extended MTTR during on-call events |
| OE-03 | AWS Config rules not enabled for compliance drift detection (e.g., unencrypted EBS, open SG rules) | Low | Configuration drift goes undetected until audit |
| OE-04 | No centralized logging aggregation strategy beyond Flow Logs | Medium | Correlating app logs with infrastructure events requires manual effort |

### Recommendations

1. **CloudWatch Dashboards:** Create an ERP operations dashboard with ALB `TargetResponseTime`, `HTTPCode_Target_5XX_Count`, ASG `GroupDesiredCapacity`, RDS `DatabaseConnections`, `CPUUtilization`, and ElastiCache `CurrConnections`.
2. **Runbooks:** Document step-by-step procedures for: (a) RDS Multi-AZ failover test, (b) ASG instance termination drill, (c) scaling event investigation, (d) certificate rotation on ALB.
3. **AWS Config:** Enable Config recorder with managed rules: `encrypted-volumes`, `rds-storage-encrypted`, `vpc-flow-logs-enabled`, `restricted-ssh`.
4. **Systems Manager:** Use SSM Patch Manager for OS patching and SSM Run Command for fleet-wide operations — eliminates SSH dependency and provides audit trail.

**Azure WAF equivalent:** Operational Excellence maps directly. Azure Monitor workbooks = CloudWatch Dashboards. Azure Automation = SSM. Azure Policy = AWS Config.

---

## Pillar 2: Security

> *Protect information, systems, and assets while delivering business value through risk assessments and mitigation strategies.*

### Strengths

| Control | Implementation |
|---------|----------------|
| Network segmentation | Three-tier subnet isolation — public, private, isolated DB |
| Security group layering | ALB → App → DB — no direct internet to app or database |
| Encryption at rest | KMS CMK for RDS, EBS volumes, ElastiCache at-rest encryption |
| Encryption in transit | TLS 1.2+ on ALB, RDS SSL connections enforced |
| WAF | OWASP managed rules, rate limiting, IP reputation |
| No static credentials | IAM instance profiles for EC2 — no access keys on instances |
| Private database tier | RDS in isolated subnets with no internet route |

### Findings

| ID | Finding | Severity | Impact |
|----|---------|----------|--------|
| SEC-01 | Amazon GuardDuty not enabled | High | No intelligent threat detection for compromised instances or anomalous API calls |
| SEC-02 | AWS CloudTrail not configured for API audit logging | High | No forensic trail for IAM/API activity |
| SEC-03 | Secrets Manager not yet integrated for DB credentials and Redis AUTH | Medium | Credentials may be managed outside rotation lifecycle |
| SEC-04 | No Service Control Policies (SCPs) defined | Low (single account) / High (multi-account) | Org-wide guardrails missing if expanding to AWS Organizations |
| SEC-05 | SSM Session Manager not enforced as sole admin access path | Medium | Potential SSH exposure if SG rules drift |

### Recommendations

1. **GuardDuty:** Enable in all regions. Integrate findings with EventBridge → SNS for alerting. GuardDuty detects cryptocurrency mining, reconnaissance, and compromised credentials — critical for ERP environments handling financial data.
2. **CloudTrail:** Organization trail (or account trail) logging to S3 with log file validation. Integrate with CloudWatch Logs for real-time alerting on root account usage and IAM policy changes.
3. **Secrets Manager:** Store RDS master credentials and Redis AUTH token with automatic rotation (30-day cycle for DB).
4. **SCPs (if multi-account):** Deny root account usage, deny unencrypted RDS creation, require IMDSv2 on EC2.
5. **Session Manager:** Remove SSH ingress from all SGs. Admin access exclusively via SSM with IAM-based authorization and session logging to S3.

**Azure WAF equivalent:** Security pillar maps 1:1. Microsoft Defender for Cloud = GuardDuty + Security Hub. Azure Activity Log = CloudTrail. Key Vault = Secrets Manager + KMS.

---

## Pillar 3: Reliability

> *Recover from infrastructure or service disruptions, dynamically acquire computing resources to meet demand, and mitigate disruptions such as misconfigurations or transient network issues.*

### Strengths

| Control | Implementation |
|---------|----------------|
| Multi-AZ compute | ASG spans 3 AZs, minimum 2 instances |
| Multi-AZ database | RDS Multi-AZ with automatic failover (< 2 min) |
| Load balancer health checks | Unhealthy instances removed from rotation automatically |
| Auto Scaling replacement | ASG replaces terminated instances |
| Per-AZ NAT Gateways | Outbound connectivity survives single AZ failure |
| Automated backups | RDS 7-day retention with PITR |
| Read replica | Reporting traffic isolated from primary OLTP |

### Findings

| ID | Finding | Severity | Impact |
|----|---------|----------|--------|
| REL-01 | Failover not tested — RDS Multi-AZ failover and ASG replacement are designed but unverified | High | Unknown actual RTO/RPO under failure |
| REL-02 | No cross-region DR strategy | Medium | Regional outage = full ERP downtime |
| REL-03 | RTO/RPO targets not formally defined | Medium | Cannot measure reliability against business requirements |
| REL-04 | Single-region deployment | Medium | Acceptable for initial migration; insufficient for mission-critical ERP at scale |
| REL-05 | ElastiCache single-shard session store — Multi-AZ failover enabled but not chaos-tested | Low | Session loss possible during cache failover event |

### Recommendations

1. **Chaos engineering approach:**
   - *ASG drill:* Terminate one EC2 instance via console. Verify ASG launches replacement within 5 minutes. Verify ALB routes traffic to remaining instances with zero user-visible errors (sessions in Redis survive).
   - *RDS drill:* Force Multi-AZ failover via `Reboot with failover`. Measure actual failover time. Verify application reconnects (connection pool retry logic required).
   - *NAT drill:* Disable one NAT Gateway route. Verify private subnets in other AZs maintain outbound connectivity via their AZ-local NAT.
2. **AWS Backup:** Configure cross-region backup copy for RDS snapshots. Target: secondary region for DR.
3. **Define targets:** RTO = 15 minutes (ERP business requirement), RPO = 5 minutes (PITR window). Test quarterly.
4. **Route 53 failover:** Configure secondary region ALB with health check failover for regional DR (Phase 2).

**Azure WAF equivalent:** Reliability pillar is identical in intent. Azure Availability Zones = AWS AZs. Azure SQL failover groups = RDS Multi-AZ + cross-region read replicas.

---

## Pillar 4: Performance Efficiency

> *Use computing resources efficiently to meet system requirements, and maintain that efficiency as demand changes and technologies evolve.*

### Strengths

| Control | Implementation |
|---------|----------------|
| ElastiCache query cache | Reduces repeated ERP lookups hitting RDS |
| Read replica | Separates reporting I/O from OLTP write path |
| Auto Scaling | Matches compute capacity to demand — no over-provisioning during off-peak |
| ALB connection management | Efficient HTTP/HTTPS connection handling and keep-alive |
| gp3 EBS / RDS storage | Baseline performance with independent IOPS scaling |

### Findings

| ID | Finding | Severity | Impact |
|----|---------|----------|--------|
| PE-01 | Instance types selected by estimate, not measured — t3.medium is a starting point | Medium | Potential under/over-provisioning |
| PE-02 | No Graviton (ARM) evaluation for compatible ERP workloads | Low | Missing 20–40% price-performance improvement on supported runtimes |
| PE-03 | Database parameter group not yet tuned against actual ERP query patterns | Medium | Default PostgreSQL settings suboptimal for ERP connection patterns |
| PE-04 | No CDN for static assets — acceptable initially but adds ALB load as user base grows | Low | Presentation tier handles static + dynamic traffic |

### Recommendations

1. **CloudWatch metrics-driven right-sizing:** Collect 2 weeks of `CPUUtilization`, `NetworkIn/Out`, and RDS `ReadIOPS`/`WriteIOPS` before changing instance types. Target 60–70% average CPU at peak.
2. **AWS Compute Optimizer:** Enable and review recommendations after 14 days of metrics. Compute Optimizer analyzes CloudWatch data and recommends instance type changes.
3. **Graviton evaluation:** If ERP application runtime supports ARM64 (Java, .NET 6+, Python, Node.js), test on `t4g.medium` in staging. Graviton instances deliver better price-performance and lower energy consumption.
4. **PgBouncer:** Deploy connection pooler on app tier in transaction pooling mode — ERP apps often open per-request DB connections, exhausting `max_connections`.

**Azure WAF equivalent:** Performance Efficiency maps directly. Azure Advisor = Compute Optimizer. Azure Ampere (ARM) VMs = Graviton.

---

## Pillar 5: Cost Optimization

> *Run systems to deliver business value at the lowest price point.*

### Strengths

| Control | Implementation |
|---------|----------------|
| Auto Scaling | Scales in during off-peak — no idle capacity overnight |
| gp3 storage | Lower cost than gp2 with configurable IOPS |
| Right-sized baseline | t3.medium / db.t3.medium — not over-provisioned for initial migration |
| Cost estimation tooling | [`cost_estimator.py`](../scripts/cost_estimator.py) models monthly spend |
| Environment tagging | Enables cost allocation by environment (dev/staging/prod) |

### Findings

| ID | Finding | Severity | Impact |
|----|---------|----------|--------|
| CO-01 | No Reserved Instance or Savings Plan coverage | Medium | Steady-state compute paying full on-demand rates (~30–40% premium) |
| CO-02 | 3 NAT Gateways in production — necessary for HA but $97+/month baseline | Low | Accepted HA cost; document in FinOps reporting |
| CO-03 | No S3 lifecycle policies for backup/log storage | Low | Log and backup storage grows unbounded |
| CO-04 | Dev/staging environments not scheduled for shutdown | Medium | Non-prod runs 24/7 at production cost profile |

### Recommendations

1. **Reserved Instances / Savings Plans:** Use Cost Explorer to identify steady-state instances (minimum ASG capacity + RDS primary). Purchase 1-year No Upfront RIs for 30–40% savings. Keep variable scaling capacity on-demand.
2. **Cost Explorer:** Enable monthly reviews with tags filter (`Environment=prod`). Set budget alerts at 80% and 100% of forecast.
3. **Dev/staging scheduling:** Use Instance Scheduler or ASG scheduled actions to scale dev to zero nights/weekends.
4. **Break-even analysis:** Run `cost_estimator.py --use-reserved-instances` to model RI savings and break-even months (included in script output).

**Azure WAF equivalent:** Cost Optimization maps directly. Azure Reservations = RIs/Savings Plans. Azure Cost Management = Cost Explorer. This project's cost script parallels the [Azure Cost Governance](../../azure-cost-governance/) analysis work.

---

## Pillar 6: Sustainability

> *Minimize the environmental impacts of running cloud workloads.*

*Note: AWS added Sustainability as the sixth pillar in 2021. Azure WAF remains five pillars (sustainability is embedded within other pillars). Knowing the sixth pillar demonstrates current framework knowledge.*

### Assessment

| Factor | Current State | Sustainability Impact |
|--------|---------------|----------------------|
| Right-sizing | t3.medium baseline — not oversized | Fewer wasted CPU cycles = lower energy per transaction |
| Auto Scaling | Scales in during off-peak hours | Eliminates idle compute consuming power 24/7 |
| Graviton potential | Not yet adopted | Graviton (ARM) instances use up to 60% less energy for same performance |
| Multi-AZ efficiency | 2+ instances always running | Necessary for HA — sustainability cost accepted for reliability |
| Serverless potential | Not applicable to ERP monolith | Container/serverless migration would improve utilization long-term |
| Storage lifecycle | Not yet configured | S3 lifecycle transitions reduce storage energy footprint |

### Findings

| ID | Finding | Severity | Impact |
|----|---------|----------|--------|
| SUS-01 | No sustainability metrics tracked (Customer Carbon Footprint Tool not reviewed) | Low | Cannot report environmental impact to stakeholders |
| SUS-02 | Graviton not evaluated | Low | Missing most energy-efficient instance option |

### Recommendations

1. **Track carbon footprint:** Review AWS Customer Carbon Footprint Tool quarterly. Report alongside cost reviews.
2. **Graviton migration:** Test ERP workload on Graviton — delivers both cost and sustainability improvement.
3. **Auto Scaling schedules:** Ensure scale-in aggressively during known off-peak windows (nights, weekends) — reduces both cost and energy.
4. **Storage tiering:** Implement S3 Intelligent-Tiering or lifecycle policies for logs and backups.

**Azure WAF equivalent:** Azure embeds sustainability within Cost Optimization and Performance Efficiency pillars. Azure Sustainability Calculator serves the same reporting purpose as AWS Customer Carbon Footprint Tool.

---

## Azure WAF vs AWS WAF — Framework Comparison

| Aspect | Azure Well-Architected Framework | AWS Well-Architected Framework |
|--------|----------------------------------|-------------------------------|
| Pillars | 5: Reliability, Security, Cost Optimization, Operational Excellence, Performance Efficiency | 6: Same five + **Sustainability** (2021) |
| Core intent | Identical — evaluate workloads against best practices | Identical |
| Review tool | [Azure Well-Architected Review](https://learn.microsoft.com/azure/well-architected/) (self-assessment + partner reviews) | [AWS Well-Architected Tool](https://aws.amazon.com/well-architected-tool/) (console-based, workload-specific) |
| Automation | Azure Advisor recommendations feed into WAF assessments | AWS Trusted Advisor + Well-Architected Tool integrated |
| Lens support | Industry lenses (SaaS, AI/ML, Data workloads) | Industry lenses (Serverless, SaaS, ML, Data Analytics, IoT) |
| Sustainability | Embedded across pillars | Dedicated sixth pillar |
| Documentation | Microsoft Learn WAF pillars | AWS WAF whitepaper + pillar-specific docs |

### Key Differences in Emphasis

1. **Sustainability:** AWS elevated it to a pillar; Azure integrates it. Both platforms provide carbon footprint tools.
2. **Tooling:** AWS Well-Architected Tool is workload-centric with milestone tracking and HRI (High-Risk Issue) identification. Azure WAF Review is documentation-driven with Advisor integration.
3. **Terminology:** "Reliability" (AWS) = "Reliability" (Azure). "Performance Efficiency" (AWS) = "Performance Efficiency" (Azure). Pillar names align; service implementations differ.
4. **Review cadence:** Both recommend review before major launches, after significant changes, and at least annually.

### Automated Assessment Tools

| Tool | Platform | Purpose |
|------|----------|---------|
| AWS Well-Architected Tool | AWS | Console workload reviews, HRI tracking, lens application |
| AWS Trusted Advisor | AWS | Best practice checks (cost, performance, security, fault tolerance) |
| Azure Well-Architected Review | Azure | Self-assessment against five pillars |
| Azure Advisor | Azure | Personalized best practice recommendations |
| Azure Score | Azure | Single compliance score across WAF pillars |

---

## Review Summary

| Pillar | Status | High-Priority Actions |
|--------|--------|----------------------|
| Operational Excellence | 🟡 Partial | Dashboards, runbooks, Config rules, SSM |
| Security | 🟡 Partial | GuardDuty, CloudTrail, Secrets Manager rotation |
| Reliability | 🟡 Partial | Chaos testing, RTO/RPO definition, cross-region DR plan |
| Performance Efficiency | 🟢 Good baseline | Compute Optimizer, Graviton eval, PgBouncer |
| Cost Optimization | 🟡 Partial | RI/Savings Plan purchase, dev scheduling |
| Sustainability | 🟢 Awareness | Carbon tracking, Graviton, storage lifecycle |

**Overall assessment:** Architecture is production-viable for initial ERP migration with strong network segmentation, Multi-AZ reliability, and IaC foundation. Priority remediation: security services (GuardDuty, CloudTrail), operational runbooks, and chaos-tested failover before go-live.

---

## Architect's Framing

> *"The Well-Architected Framework is the same conversation on both platforms. Reliability means designing for failure. Security means Zero Trust and least privilege. Cost means right-sizing before scaling. The vocabulary differs; the engineering judgment does not."*

This review was conducted with the same rigor applied to Azure WAF assessments in AZ-305 engagements. The findings are actionable, prioritized, and mapped to both AWS services and their Azure equivalents — because multi-cloud architecture is not about knowing every service name. It is about applying consistent engineering judgment regardless of platform.

---

## Related Documents

| Document | Purpose |
|----------|---------|
| [`three-tier-design.md`](three-tier-design.md) | Architecture under review |
| [`azure-aws-mapping.md`](azure-aws-mapping.md) | Service equivalence reference |
| [`../scripts/cost_estimator.py`](../scripts/cost_estimator.py) | Cost Optimization pillar tooling |
| [`../docs/design-decisions.md`](../docs/design-decisions.md) | ADRs for key decisions |
