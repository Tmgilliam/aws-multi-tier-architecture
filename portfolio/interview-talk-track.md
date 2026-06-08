# Interview Talk Track: AWS Multi-Tier Architecture

**Dr. Tatianna Gilliam** | Cloud & AI Architect | AZ-305 | AI-102 | AZ-104

Three versions for different interviewer contexts. Each connects to the broader MTP portfolio and multi-cloud reference library.

---

## Version 1: "You're Azure-certified. Why should we trust your AWS architecture design?"

**Setup:** Interviewer sees Azure Expert certs and asks why they should trust AWS architecture from someone without SAP-C02 yet.

**Answer (2 minutes):**

> Fair question — and I would ask the same thing in your position.
>
> Here is how I frame it: **AZ-305 maps directly to SAP-C02.** Both certifications test the same architect judgment — design for reliability, security, cost, and operational excellence across compute, networking, storage, identity, and governance. I hold AZ-305 at Expert level. The AWS Solutions Architect Professional exam tests the same decision-making with different service names.
>
> **The Well-Architected Framework transfers completely.** I have conducted Azure WAF reviews in production engagements — reliability means Multi-AZ, security means Zero Trust and least privilege, cost means right-size before you scale. AWS added a sixth pillar — Sustainability — but the five core pillars are identical in intent. The [`well-architected-review.md`](../architecture/well-architected-review.md) in this project is the proof: same rigor, AWS vocabulary.
>
> **The service vocabulary transfers in days; the design thinking does not.** I did not learn architecture on AWS. I learned it running an ERP environment on-premises for three years, then validated it on Azure with AZ-104, AZ-305, and AI-102. This AWS project is the first deployment proof — three-tier VPC, ALB, ASG, RDS Multi-AZ, WAF, ElastiCache — with Azure equivalents documented for every component.
>
> **What you get with me that an AWS-only architect may not have:** genuine multi-cloud fluency. I maintain a trilogy of mapping documents — Azure ↔ AWS (this project), Azure ↔ GCP (GCP Enterprise Data Pipeline), cross-referenced for interview use. When your estate includes both AWS and Azure, I do not need a translation layer. I have already written one.
>
> I am on the AWS certification path: SAA-C03 → SAP-C02 → MLS-C01. This project is the foundation. The certification validates what the project already demonstrates — architect judgment applied to AWS.

**Follow-up they might ask:** "What would you do differently on AWS vs Azure for this ERP?"

> Networking model is the biggest operational difference — AWS VPC requires explicit Internet Gateway and per-AZ NAT Gateways; Azure VNet handles internet routing at the platform level. Identity is different — IAM instance profiles replace Managed Identity, but the pattern is the same: no static credentials on compute. For this ERP specifically, I would choose PostgreSQL on RDS or SQL Server on RDS depending on the ERP's database requirement — same decision I would make between Azure SQL and PostgreSQL Flexible Server. The three-tier pattern is identical.

---

## Version 2: "Walk me through a three-tier AWS architecture."

**Setup:** Technical screen or architecture interview. They want depth, not slides.

**Answer (3–4 minutes):**

> I will walk through the ERP architecture I designed — enterprise three-tier, production HA, the same workload class I operated on-premises for three years.
>
> **Network first.** VPC with a /16 CIDR across three Availability Zones. Three subnet tiers: public subnets for the ALB and NAT Gateways, private subnets for the application tier, isolated database subnets with no internet route. One NAT Gateway per AZ — not one shared NAT. A shared NAT is a single-AZ dependency; if that AZ fails, every private subnet loses outbound connectivity even if app instances in other AZs are healthy. I learned that pattern from Azure NAT Gateway design in AZ-305 — same anti-pattern on both platforms.
>
> **Presentation tier.** Internet-facing Application Load Balancer with HTTPS termination on 443, HTTP redirect from 80. AWS WAF in front — OWASP managed rule set, rate limiting at 2,000 requests per five minutes per IP, IP reputation lists. Route 53 with health check failover for DNS-level resilience. CloudFront is optional — I documented when to add it, but initial ERP migration does not need CDN until static asset traffic justifies it.
>
> **Application tier.** EC2 Auto Scaling Group — minimum two instances across three AZs. Single-AZ is never acceptable for production ERP: AZ outages happen, maintenance windows compound risk, and ASG cannot provide HA without multi-AZ distribution. Launch template with Amazon Linux 2023, encrypted gp3 root volume, IAM instance profile — no static credentials. Target group health check on `/health` port 8080. CPU-based scaling: above 70% scale out, below 30% scale in, 300-second cooldown.
>
> Session state goes to ElastiCache Redis — not ALB sticky sessions. Sticky sessions are an anti-pattern for ASG-backed apps: scale-in events evict users, rolling deploys break sessions, and you create hidden coupling to specific nodes. Redis gives any instance the ability to serve any request.
>
> **Database tier.** RDS PostgreSQL Multi-AZ — synchronous standby, automatic failover under two minutes. Read replica for reporting queries — separate read traffic from OLTP writes. Seven-day backup retention with point-in-time recovery. KMS customer-managed key for encryption at rest. Parameter group tuned for ERP — connection limits, statement timeout, idle transaction timeout.
>
> **Security layering.** Security groups, not CIDR rules between tiers: ALB SG accepts 443 from internet, App SG accepts 8080 from ALB SG only, DB SG accepts 5432 from App SG only. No SSH — admin access via SSM Session Manager.
>
> **Well-Architected gaps I documented honestly:** GuardDuty and CloudTrail not yet enabled, chaos testing not yet performed, no RI coverage yet. I do not present architecture as finished — I present it as WAF-reviewed with prioritized remediation. That is what AZ-305 taught me to do.

**Follow-up they might ask:** "How would you test failover?"

> Chaos engineering approach, three drills. One: terminate an EC2 instance, verify ASG replaces it within five minutes and ALB routes around it — sessions survive because they are in Redis. Two: force RDS Multi-AZ failover via reboot-with-failover, measure actual RTO, verify application reconnects with pool retry logic. Three: disable one NAT Gateway route, verify other AZs maintain outbound via their local NAT. Document results, compare against RTO/RPO targets, repeat quarterly.

---

## Version 3: "Compare AWS and Azure for enterprise workloads."

**Setup:** VP-level or enterprise architect interview. They want judgment, not a feature checklist.

**Answer (2–3 minutes):**

> I do not pick winners. I pick the right tool for the workload and the enterprise context.
>
> **Microsoft-heavy enterprises → Azure.** If the estate runs Active Directory, Office 365, Enterprise Agreement with Microsoft, SQL Server licenses with Software Assurance, or Dynamics — Azure is the natural home. Hybrid identity with Entra Connect, Azure Arc for server management, and Azure SQL with license mobility reduce friction and cost. I designed the Azure Landing Zone Reference Architecture in MTP for exactly this scenario — 1,900 servers, ERP-heavy, healthcare manufacturing.
>
> **Cloud-native, AWS-first enterprises → AWS.** If the organization already runs on AWS, has AWS-trained operations teams, or targets services like Netflix-scale microservices, Lambda-first architectures, or SageMaker ML pipelines — AWS is the right choice. AWS has the broadest service catalog, the most mature serverless ecosystem, and the deepest bench of AWS-skilled engineers in the market.
>
> **Data and ML-heavy workloads → GCP.** BigQuery's serverless warehouse, Vertex AI Feature Store, and Apache Beam on Dataflow for unified batch/streaming — I chose GCP for the ERP AI Delay Risk production deployment and the Enterprise Data Pipeline for specific technical reasons documented in that project.
>
> **For the ERP three-tier specifically:** both AWS and Azure deliver production-grade HA. RDS Multi-AZ and Azure SQL zone-redundant HA are equivalent. ALB and Application Gateway are equivalent. The decision driver is not technical capability — it is organizational context. Existing Azure EA and Entra ID → Azure. Existing AWS Organization and IAM Identity Center → AWS. Greenfield with no preference → evaluate cost, team skills, and compliance requirements.
>
> **What makes me differentiated:** I can have this conversation with a mapping document open — [`azure-aws-mapping.md`](../architecture/azure-aws-mapping.md) — and translate any component in either direction. That is not theoretical. Every architecture document in MTP includes multi-cloud equivalents. The trilogy — Azure ↔ AWS, Azure ↔ GCP, GCP ↔ AWS — is the reference library behind every platform-agnostic claim I make.
>
> A VP-level architect advises on fit, not preference. My job is to reduce risk for the business — and platform choice is a business decision with technical inputs, not a technical decision with business justification bolted on afterward.

**Follow-up they might ask:** "What about Google? They run competitive cloud platforms."

> Google hires architects who understand competitive platforms — that is explicitly valuable. Understanding AWS deeply makes me better at explaining why GCP's approach differs, not just that it differs. BigQuery serverless vs Redshift provisioned clusters vs Synapse dedicated pools — I can articulate the architectural trade-off, not recite marketing. Google Cloud sales and customer engineering teams need people who can meet AWS-native customers where they are.

---

## Quick Reference — Key Numbers

| Metric | Value | Source |
|--------|-------|--------|
| VPC CIDR | 10.0.0.0/16 | three-tier-design.md |
| AZ count | 3 | HA requirement |
| ASG min/desired/max | 2/2/10 | compute.tf |
| RDS failover RTO | < 2 min | RDS Multi-AZ SLA |
| Backup retention | 7 days + PITR | database.tf |
| WAF rate limit | 2,000 req / 5 min / IP | security.tf |
| Prod monthly cost (est.) | ~$450–550 | cost_estimator.py |
| RI savings (EC2) | ~37% | cost_estimator.py |

---

## Related Documents

| Document | Use in interview |
|----------|------------------|
| [`three-tier-design.md`](../architecture/three-tier-design.md) | Version 2 walkthrough source |
| [`well-architected-review.md`](../architecture/well-architected-review.md) | WAF findings and remediation |
| [`azure-aws-mapping.md`](../architecture/azure-aws-mapping.md) | Version 3 comparison source |
| [`case-study.md`](case-study.md) | Written portfolio narrative |
| [`resume-bullets.md`](resume-bullets.md) | LinkedIn/resume language |
