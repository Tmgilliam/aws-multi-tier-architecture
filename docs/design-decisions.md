# Design Decisions — AWS Multi-Tier ERP Architecture

**Dr. Tatianna Gilliam** | Cloud & AI Architect

Architecture Decision Records (ADRs) for key choices in this project.

---

## ADR-001: Three-Tier VPC Over Two-Tier

**Status:** Accepted  
**Context:** ERP workload requires presentation, application, and database separation for security and scaling independence.  
**Decision:** Three subnet tiers — public (ALB/NAT), private (app/cache), isolated (database).  
**Alternatives:** Two-tier (public/private with DB in private) — rejected because DB tier would share route table with app tier and have unnecessary outbound internet path via NAT.  
**Azure equivalent:** Same three-tier VNet design used in Azure Landing Zone Corp workloads.

---

## ADR-002: One NAT Gateway Per AZ

**Status:** Accepted  
**Context:** Private subnets need outbound internet for patching (SSM), package repos, and external API calls.  
**Decision:** Deploy one NAT Gateway per AZ in the corresponding public subnet.  
**Alternatives:** Single shared NAT Gateway — rejected as HA anti-pattern (single AZ dependency). NAT instances — rejected (operational overhead, not managed).  
**Cost impact:** ~$97/month for 3 NAT Gateways in production. Accepted as HA cost.

---

## ADR-003: ElastiCache for Session State (No Sticky Sessions)

**Status:** Accepted  
**Context:** ASG-backed application tier scales horizontally; sessions must survive instance replacement.  
**Decision:** Externalize session state to ElastiCache Redis with Multi-AZ failover.  
**Alternatives:** ALB sticky sessions — rejected (anti-pattern for ASG). Database session store — rejected ( adds DB load for non-transactional data).

---

## ADR-004: RDS Multi-AZ PostgreSQL

**Status:** Accepted  
**Context:** ERP requires relational database with HA failover and point-in-time recovery.  
**Decision:** RDS PostgreSQL 15 Multi-AZ with read replica for reporting.  
**Alternatives:** Aurora PostgreSQL — viable upgrade path for higher throughput. SQL Server on RDS — use if ERP requires T-SQL features. Self-managed on EC2 — rejected (operational burden).

---

## ADR-005: Terraform Over CloudFormation

**Status:** Accepted  
**Context:** MTP portfolio includes Azure (Bicep), GCP (Terraform), and AWS projects. Multi-cloud IaC consistency matters.  
**Decision:** Terraform for AWS infrastructure.  
**Alternatives:** CloudFormation/CDK — better AWS-native integration but breaks multi-cloud IaC consistency across MTP projects.

---

## ADR-006: IAM Instance Profiles (No Static Credentials)

**Status:** Accepted  
**Context:** WAF Security pillar requires no long-lived credentials on compute.  
**Decision:** EC2 instances use IAM instance profile with SSM and CloudWatch permissions only.  
**Azure equivalent:** System-assigned Managed Identity on VMSS.

---

## ADR-007: WAF on ALB (Regional)

**Status:** Accepted  
**Context:** ERP web interface exposed to internet requires OWASP protection and rate limiting.  
**Decision:** AWS WAF Web ACL associated with ALB — regional scope.  
**Alternatives:** CloudFront + WAF — add when CDN is deployed (ADR-008). Third-party WAF — rejected for initial migration simplicity.

---

## ADR-008: CloudFront Deferred to Phase 2

**Status:** Accepted  
**Context:** ERP initial migration is dynamic-content-heavy; static asset CDN benefit unproven.  
**Decision:** Document CloudFront as optional; deploy after traffic profiling.  
**Trigger criteria:** Static assets > 20% of ALB bandwidth, or global user base with latency requirements.

---

## ADR-009: Graviton Evaluation in Staging

**Status:** Proposed  
**Context:** WAF Performance Efficiency and Sustainability pillars recommend ARM instances.  
**Decision:** Evaluate t4g.medium in staging after application compatibility testing.  
**Prerequisite:** ERP runtime confirmed ARM64-compatible (Java 11+, .NET 6+, Python 3.9+).

---

## ADR-010: Cross-Region DR Deferred to Phase 2

**Status:** Accepted  
**Context:** Initial migration is single-region; business RTO/RPO allows regional risk temporarily.  
**Decision:** Single-region Multi-AZ for Phase 1. AWS Backup cross-region copy in Phase 2.  
**Trigger criteria:** Business mandates RTO < 15 minutes for regional failure, or compliance requires geographic redundancy.
