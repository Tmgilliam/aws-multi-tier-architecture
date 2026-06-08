# Three-Tier AWS Architecture — Enterprise ERP Workload

**Dr. Tatianna Gilliam** | Cloud & AI Architect | AZ-305 | AI-102 | AZ-104  
**Project:** AWS Multi-Tier Architecture + Well-Architected Review  
**Workload:** Enterprise ERP (Sage 100 / similar — three years on-premises operations experience)

---

## Executive Summary

This document defines a production-grade three-tier AWS architecture for hosting an enterprise ERP workload migrated from on-premises infrastructure. The design prioritizes high availability across multiple Availability Zones, defense-in-depth security, operational observability, and explicit mapping to Azure equivalents — reflecting a multi-cloud architect extending AZ-305 (Azure Solutions Architect Expert) patterns to AWS SAP-C02 territory.

**Design principles:**

- No single point of failure in any tier
- Private subnets for application and database tiers — no direct internet exposure
- Session state externalized to ElastiCache — sticky sessions are an anti-pattern
- Infrastructure as Code (Terraform) for repeatable, auditable deployments
- Well-Architected Framework alignment documented in [`well-architected-review.md`](well-architected-review.md)

---

## Architecture Diagram

```
                                    Internet
                                        │
                              ┌─────────▼─────────┐
                              │    Route 53       │
                              │  (DNS + health    │
                              │   check failover) │
                              └─────────┬─────────┘
                                        │
                              ┌─────────▼─────────┐
                              │   CloudFront      │  ← optional: static assets
                              │   (CDN)           │
                              └─────────┬─────────┘
                                        │
                              ┌─────────▼─────────┐
                              │   AWS WAF         │
                              │  OWASP + rate     │
                              │  limit + IP rep   │
                              └─────────┬─────────┘
                                        │
┌───────────────────────────────────────▼───────────────────────────────────────┐
│  PRESENTATION TIER — Public Subnets (3 AZs)                                   │
│  ┌─────────────────────────────────────────────────────────────────────────┐  │
│  │              Application Load Balancer (ALB)                            │  │
│  │  HTTPS :443 termination │ path-based routing │ health checks            │  │
│  └────────────────────────────────┬────────────────────────────────────────┘  │
└───────────────────────────────────┼───────────────────────────────────────────┘
                                    │
┌───────────────────────────────────▼───────────────────────────────────────────┐
│  APPLICATION TIER — Private Subnets (3 AZs)                                   │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐                         │
│  │ EC2 (ASG)    │  │ EC2 (ASG)    │  │ EC2 (ASG)    │  min 2, max 10        │
│  │ AZ-a         │  │ AZ-b         │  │ AZ-c         │  CPU-based scaling      │
│  └──────┬───────┘  └──────┬───────┘  └──────┬───────┘                         │
│         │                 │                 │                                 │
│         └─────────────────┼─────────────────┘                                 │
│                           │                                                   │
│              ┌────────────▼────────────┐                                      │
│              │ ElastiCache (Redis)     │  session state + query cache         │
│              │ Private subnet          │                                      │
│              └────────────┬────────────┘                                      │
└───────────────────────────┼───────────────────────────────────────────────────┘
                            │
┌───────────────────────────▼───────────────────────────────────────────────────┐
│  DATABASE TIER — Isolated Subnets (3 AZs)                                     │
│  ┌─────────────────────────────┐  ┌─────────────────────────────┐             │
│  │ RDS PostgreSQL / SQL Server │  │ RDS Read Replica            │             │
│  │ Multi-AZ (primary)          │  │ (reporting queries)         │             │
│  │ KMS encryption at rest      │  │                             │             │
│  └─────────────────────────────┘  └─────────────────────────────┘             │
└───────────────────────────────────────────────────────────────────────────────┘

NAT Gateway (one per AZ) in public subnets — private tier outbound only
VPC Flow Logs → CloudWatch Logs
```

---

## Presentation Tier

### Application Load Balancer (ALB)

| Attribute | Design Decision |
|-----------|-----------------|
| Type | Application Load Balancer (Layer 7) |
| Scheme | Internet-facing |
| Listeners | HTTPS :443 (TLS termination), HTTP :80 → redirect to :443 |
| Routing | Path-based routing for `/api/*`, `/static/*`, default to ERP app |
| Health checks | HTTP GET `/health` on target group port 8080 |
| Target | EC2 Auto Scaling Group instances in private subnets |

**Why ALB over NLB:** ERP workloads require HTTP-level routing, host/path rules, and integration with AWS WAF. NLB is appropriate for TCP/UDP passthrough or extreme low-latency scenarios — not this workload.

**Azure equivalent:** Azure Application Gateway (v2) with WAF SKU. Same Layer 7 termination, path-based routing, and backend pool health probes. Application Gateway uses backend pools instead of target groups; health probes map directly to ALB health checks.

### AWS WAF

| Rule Group | Purpose |
|------------|---------|
| AWSManagedRulesCommonRuleSet | OWASP Top 10 protection |
| AWSManagedRulesKnownBadInputsRuleSet | Known malicious payloads |
| Rate-based rule | 2,000 requests / 5 min per IP (tunable) |
| IP reputation lists | AWS IP reputation + optional custom block list |

WAF is associated with the ALB Web ACL. All traffic passes through WAF before reaching the ALB listener.

**Azure equivalent:** Azure WAF integrated with Application Gateway or Azure Front Door. Same OWASP Core Rule Set (CRS) managed rulesets, custom rules, and rate limiting. Azure WAF on App Gateway is the closest architectural match.

### CloudFront (Optional)

| When to Add | When to Skip |
|-------------|--------------|
| ERP serves static assets (JS bundles, CSS, images, PDF templates) | All assets served dynamically from app tier |
| Global user base with latency-sensitive UI | Single-region user base |
| Need edge caching to reduce ALB load | Internal ERP with VPN-only access |

**Recommendation for initial migration:** Deploy without CloudFront. Add after baseline stability when static asset traffic profile is measured. Origin = ALB with Origin Access Control if needed.

**Azure equivalent:** Azure CDN or Azure Front Door. Front Door combines CDN + WAF + global load balancing — closer to CloudFront + WAF + Route 53 combined. Azure CDN alone maps to CloudFront's caching role.

### Route 53

| Feature | Configuration |
|---------|---------------|
| Record type | Alias A record → ALB |
| Routing policy | Failover (primary + secondary health-checked endpoints) or weighted for blue/green |
| Health checks | HTTPS health check against `/health` every 30 seconds |
| Failover RTO | DNS TTL 60s + health check interval ≈ 90s detection |

**Azure equivalent:** Azure DNS (hosted zones) with Traffic Manager for global routing, or Front Door for integrated health probes and failover. Route 53 health check failover maps to Traffic Manager priority routing with endpoint monitoring.

---

## Application Tier

### EC2 Auto Scaling Group

| Attribute | Value | Rationale |
|-----------|-------|-----------|
| Min / Desired / Max | 2 / 2 / 10 | Minimum 2 ensures HA; max handles month-end batch peaks |
| AZ distribution | All 3 private subnets | Mandatory — see HA section below |
| Launch template | Amazon Linux 2023, t3.medium | ERP-compatible Linux baseline; right-size after metrics |
| Scaling policy | CPU > 70% scale out, < 30% scale in | 300s cooldown prevents thrashing |
| Health check type | ELB | ASG replaces instances failing ALB health checks |

**Why single-AZ is never acceptable for production ERP:**

1. **Availability Zone failure is real.** AWS AZ outages occur multiple times per year. A single-AZ deployment loses the entire application tier during an AZ event — ERP downtime stops order processing, inventory updates, and financial close.
2. **ERP has hard uptime expectations.** Manufacturing and distribution ERP (Sage 100, SAP B1, NetSuite on-prem equivalents) typically carry 99.9%+ SLA expectations from business stakeholders. Single-AZ EC2 delivers ~99.5% at best.
3. **Maintenance windows compound risk.** AWS performs periodic AZ maintenance. Single-AZ means every maintenance event is a planned outage.
4. **Auto Scaling requires multi-AZ.** ASG distributes instances across AZs for replacement during scale events and health check failures. Single-AZ ASG cannot survive instance-level failures without downtime.

**Azure equivalent:** Azure Virtual Machine Scale Sets (VMSS) with zone redundancy across Availability Zones. VMSS instance count, autoscale rules, and health extension map directly to ASG scaling policies and ELB health checks.

### Launch Template

| Component | Configuration |
|-----------|---------------|
| AMI | Amazon Linux 2023 (latest) |
| Instance type | t3.medium (2 vCPU, 4 GiB) — baseline; right-size with Compute Optimizer |
| IAM instance profile | `erp-app-role` — SSM, CloudWatch, S3 read for config |
| EBS root volume | gp3, 30 GiB, encrypted with KMS CMK |
| User data | Bootstrap: install ERP runtime, CloudWatch agent, register with config bucket |
| Security group | App SG — inbound 8080 from ALB SG only |

**Azure equivalent:** VMSS model with Azure Image Gallery custom image, managed identity (replaces instance profile), Azure Disk Encryption, and cloud-init/custom script extension for bootstrap.

### Target Group

| Setting | Value |
|---------|-------|
| Protocol / Port | HTTP :8080 |
| Health check path | `/health` |
| Healthy threshold | 2 consecutive successes |
| Unhealthy threshold | 3 consecutive failures |
| Interval / Timeout | 30s / 5s |
| Deregistration delay | 30s (allows in-flight ERP transactions to complete) |

### Session Management — ElastiCache (Redis)

**Architecture:** All session state stored in Redis cluster mode disabled (single shard for session use case), Multi-AZ with automatic failover.

| Why Redis for Sessions | Why Sticky Sessions Are an Anti-Pattern |
|------------------------|----------------------------------------|
| Any ASG instance can serve any request | ALB sticky sessions pin users to one instance |
| Instance termination doesn't lose sessions | Instance termination drops all pinned sessions |
| Scale-in events don't evict active users | Scale-in evicts users on terminated instances |
| Enables rolling deployments without user impact | Rolling deploy breaks sessions on replaced instances |
| Matches twelve-factor app principles | Creates hidden state coupling to specific nodes |

**Implementation:** Application writes session to Redis on login; reads session on every request. Session TTL aligned with ERP idle timeout (typically 30–60 minutes). Redis AUTH token stored in Secrets Manager.

**Azure equivalent:** Azure Cache for Redis (Premium tier for zone redundancy and persistence). Same session externalization pattern. Azure App Gateway cookie-based affinity is the sticky session equivalent — disable it.

---

## Database Tier

### Amazon RDS — Primary (Multi-AZ)

| Attribute | Configuration |
|-----------|---------------|
| Engine | PostgreSQL 15 (or SQL Server if ERP requires — Sage 100 ODBC often pairs with SQL Server) |
| Instance class | db.t3.medium (baseline) |
| Multi-AZ | Enabled — synchronous standby in different AZ |
| Failover | Automatic, typically < 60 seconds (AWS SLA: < 2 min) |
| Storage | gp3, 100 GiB, autoscaling to 500 GiB |
| Encryption | KMS customer-managed key (CMK) |
| Backups | Automated, 7-day retention, point-in-time recovery (PITR) |
| Maintenance window | Sunday 04:00–05:00 UTC |

**Azure equivalent:** Azure SQL Database (Business Critical or General Purpose with zone-redundant configuration) or SQL Server on Azure VMs with Always On availability groups. RDS Multi-AZ maps most directly to Azure SQL zone-redundant HA — automatic failover, synchronous replica, transparent to application connection string (with retry logic).

### Read Replica

| Purpose | Configuration |
|---------|---------------|
| Reporting / BI queries | Separate read traffic from OLTP writes |
| ERP batch reports | Month-end financial reports, inventory valuation |
| Connection routing | Application read-only connection pool → replica endpoint |

Read replicas are asynchronous — acceptable for reporting where seconds of lag are tolerable. Not for real-time inventory if strict consistency is required.

**Azure equivalent:** Azure SQL read scale-out (built-in read replicas on Business Critical tier) or geo-replicas for cross-region read.

### Parameter Group — ERP-Specific Tuning

| Parameter | Recommended Value | Rationale |
|-----------|-------------------|-----------|
| `max_connections` | 200–500 (based on app pool size) | ERP connection storms during batch jobs |
| `shared_buffers` | 25% of instance RAM | PostgreSQL buffer cache |
| `statement_timeout` | 300000 ms (5 min) | Prevent runaway report queries |
| `idle_in_transaction_session_timeout` | 60000 ms | Kill abandoned ERP transactions |
| `log_min_duration_statement` | 1000 ms | Capture slow queries for tuning |
| Connection pooling | PgBouncer on app tier (transaction mode) | ERP apps often open per-request connections |

**Azure equivalent:** Azure SQL elastic pools for connection pooling at platform level, or database-scoped configuration (`MAXDOP`, `QUERY_GOVERNOR_COST_LIMIT`) for SQL Server workloads.

### ElastiCache (Redis) — Query Result Cache

Separate Redis cluster (or logical DB index on session cluster for dev) for caching high-frequency ERP lookups:

- Item master lookups by SKU
- Customer credit limits
- Warehouse location codes
- GL account mappings

TTL: 5–15 minutes depending on data volatility. Cache invalidation on write via application event or short TTL.

**Azure equivalent:** Azure Cache for Redis — same pattern. Use separate database indexes (0 = sessions, 1 = query cache) in non-production; separate clusters in production for blast radius isolation.

---

## Network Design

### VPC Layout

| Component | CIDR / Count | Purpose |
|-----------|--------------|---------|
| VPC | 10.0.0.0/16 | Single region, multi-AZ |
| Public subnets | 10.0.1.0/24, 10.0.2.0/24, 10.0.3.0/24 | ALB, NAT Gateways |
| Private subnets | 10.0.11.0/24, 10.0.12.0/24, 10.0.13.0/24 | EC2 ASG, ElastiCache |
| Isolated (DB) subnets | 10.0.21.0/24, 10.0.22.0/24, 10.0.23.0/24 | RDS — no internet route |
| DNS | enableDnsHostnames + enableDnsSupport | Required for RDS/ElastiCache endpoints |

### Internet Gateway

Attached to VPC. Route table association: public subnets only (`0.0.0.0/0 → igw`).

**Azure equivalent:** Implicit internet routing on Azure VNet public subnets via default route to Internet (or explicit UDR). Azure doesn't have a separate IGW resource — routing is platform-managed.

### NAT Gateway — One Per AZ

| Design | Rationale |
|--------|-----------|
| 3 NAT Gateways (one per public subnet/AZ) | AZ-independent outbound connectivity |
| **Anti-pattern: single shared NAT** | Single NAT Gateway is in one AZ. If that AZ fails, all private subnets lose outbound internet (patching, API calls, package repos) even if app instances in other AZs are healthy |

Cost note: 3 NAT Gateways ≈ $97/month baseline. This is the cost of HA outbound connectivity. For dev/staging, a single NAT is acceptable; production ERP requires per-AZ NAT.

**Azure equivalent:** Azure NAT Gateway — deploy one per subnet/AZ for the same HA pattern. Same anti-pattern applies to a single shared NAT Gateway in one zone.

### Route Tables

| Route Table | Associated Subnets | Routes |
|-------------|-------------------|--------|
| Public | 3 public subnets | `0.0.0.0/0 → IGW` |
| Private | 3 private subnets | `0.0.0.0/0 → NAT Gateway (same AZ)` |
| Isolated | 3 DB subnets | Local VPC only — no internet route |

Each private subnet routes to the NAT Gateway in the **same AZ** to avoid cross-AZ NAT traffic charges and single-AZ dependency.

### Security Groups — Layered Model

```
Internet → ALB SG (inbound 443, 80 from 0.0.0.0/0)
              → App SG (inbound 8080 from ALB SG only)
                   → DB SG (inbound 5432 from App SG only)
                   → Cache SG (inbound 6379 from App SG only)
```

No direct internet access to application or database tiers. SSH/RDP not exposed — use AWS Systems Manager Session Manager for administrative access.

**Azure equivalent:** Network Security Groups (NSGs) with the same layered rules. NSGs are stateful like Security Groups. Azure Application Gateway sits in a dedicated subnet with its own NSG — same pattern as ALB SG.

### VPC Flow Logs

| Setting | Value |
|---------|-------|
| Traffic type | ALL (accepted + rejected) |
| Destination | CloudWatch Logs |
| Retention | 30 days (production), 7 days (dev) |
| IAM role | Dedicated Flow Logs role |

Flow Logs enable security investigation (rejected connection patterns), cost attribution, and compliance evidence.

**Azure equivalent:** NSG flow logs → Log Analytics or Storage Account. Same investigative and compliance purpose.

---

## Azure ↔ AWS Component Mapping (Quick Reference)

| AWS Component | Azure Equivalent |
|---------------|------------------|
| Application Load Balancer | Azure Application Gateway |
| AWS WAF | Azure WAF (App Gateway / Front Door integrated) |
| CloudFront | Azure CDN / Azure Front Door |
| Route 53 | Azure DNS (+ Traffic Manager for failover) |
| EC2 Auto Scaling Group | Azure VM Scale Sets (VMSS) |
| Launch Template | VMSS + Azure Image Gallery |
| RDS Multi-AZ | Azure SQL (zone-redundant HA) |
| RDS Read Replica | Azure SQL read scale-out |
| ElastiCache (Redis) | Azure Cache for Redis |
| VPC | Azure Virtual Network |
| Security Groups | Network Security Groups (NSGs) |
| NAT Gateway | Azure NAT Gateway |
| Internet Gateway | Platform-managed (VNet default route) |
| VPC Flow Logs | NSG Flow Logs |
| KMS | Azure Key Vault (keys) |
| Secrets Manager | Azure Key Vault (secrets) |
| IAM Instance Profile | Managed Identity |
| Systems Manager | Azure Arc / Run Command / Automation |

Full mapping reference: [`azure-aws-mapping.md`](azure-aws-mapping.md)

---

## Related Documents

| Document | Purpose |
|----------|---------|
| [`well-architected-review.md`](well-architected-review.md) | Six-pillar WAF assessment |
| [`azure-aws-mapping.md`](azure-aws-mapping.md) | Multi-cloud service equivalence |
| [`../infrastructure/`](../infrastructure/) | Terraform IaC |
| [`../docs/design-decisions.md`](../docs/design-decisions.md) | Architecture decision records |
| [`../docs/migration-from-on-prem.md`](../docs/migration-from-on-prem.md) | On-prem → AWS runbook |

---

**Architect's note:** This is the same three-tier pattern I have operated on-premises for three years — presentation, application, database — with the cloud difference that AWS makes HA mechanisms (Multi-AZ, ASG, ALB health checks) infrastructure primitives instead of manual clustering scripts. The AZ-305 design thinking transfers directly; the service names are what you learn in the first week on AWS.
