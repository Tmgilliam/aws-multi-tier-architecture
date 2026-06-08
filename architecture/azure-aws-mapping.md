# Azure ↔ AWS Service Mapping Reference

**Dr. Tatianna Gilliam** | Cloud & AI Architect | AZ-305 | AI-102 | AZ-104  
**Project:** AWS Multi-Tier Architecture + Well-Architected Review  
**Purpose:** Definitive multi-cloud service equivalence for interview and architecture work

---

## How to Use This Document

Each table maps services by architectural category. Three columns:

- **Azure Service** — what you know from AZ-305 / AZ-104
- **AWS Service** — the AWS equivalent used in this project or the broader architect toolkit
- **Key Difference** — the nuance that matters in design decisions, not just name translation

This document is **Part 1 of a trilogy:**

| Document | Coverage | Project |
|----------|----------|---------|
| **Azure ↔ AWS** (this doc) | Full-stack enterprise architecture | AWS Multi-Tier Architecture |
| **Azure ↔ GCP** | Data platform and ML pipeline | GCP Enterprise Data Pipeline |
| **GCP ↔ AWS** | Cross-reference between hyperscalers | Referenced in both projects |

Together they form the multi-cloud reference library that backs every "I'm platform-agnostic" claim in an interview.

---

## Compute

| Category | Azure Service | AWS Service | Key Difference |
|----------|---------------|-------------|----------------|
| Virtual machines | Azure Virtual Machines | Amazon EC2 | Same IaaS model; EC2 has more instance families (Graviton ARM, bare metal, HPC). Azure Reserved VM Instances map to EC2 Reserved Instances / Savings Plans. |
| Auto-scaling VM fleet | Virtual Machine Scale Sets (VMSS) | EC2 Auto Scaling Group + Launch Template | VMSS integrates load balancer backend pools natively; ASG requires explicit target group attachment. Both support zone distribution. |
| Custom machine images | Azure Shared Image Gallery | EC2 AMI + Image Builder | Image Builder automates pipeline; Azure Gallery supports versioning and replication across regions/subscriptions. |
| Container orchestration | Azure Kubernetes Service (AKS) | Amazon EKS | EKS control plane is AWS-managed ($0.10/hr); AKS control plane is free. Both support Fargate/serverless nodes (EKS Fargate / AKS Virtual Nodes). |
| Serverless containers | Azure Container Apps | AWS Fargate (ECS/EKS) | Container Apps includes built-in scaling, Dapr, and ingress. Fargate is compute-only — you bring ECS/EKS orchestration. |
| Serverless functions | Azure Functions | AWS Lambda | Lambda has broader runtime support and longer max timeout (15 min). Functions integrates tightly with Azure Event Grid and Logic Apps. |
| Platform-as-a-Service | Azure App Service | AWS Elastic Beanstalk / App Runner | App Service is more fully managed (runtime, scaling, deployment slots). Beanstalk is lighter PaaS; App Runner is container-native PaaS. |
| Batch / HPC | Azure Batch | AWS Batch | Both schedule containerized batch jobs on managed compute fleets. AWS Batch integrates with Spot instances for cost savings. |
| VM management | Azure Arc | AWS Systems Manager | Arc extends Azure management to on-prem and other clouds. SSM is AWS-native fleet management (patch, run command, session access). |

---

## Networking

| Category | Azure Service | AWS Service | Key Difference |
|----------|---------------|-------------|----------------|
| Virtual network | Azure Virtual Network (VNet) | Amazon VPC | VPC is mandatory for all AWS resources; VNet is similarly foundational. AWS uses explicit IGW resource; Azure internet routing is platform-managed. |
| Layer 7 load balancer | Azure Application Gateway | Application Load Balancer (ALB) | Both support path-based routing, SSL termination, WAF integration. App Gateway has built-in WAF SKU; ALB requires separate WAF Web ACL. |
| Layer 4 load balancer | Azure Load Balancer | Network Load Balancer (NLB) | NLB preserves source IP and handles millions of RPS. Azure LB offers Standard (anycast) and Gateway SKU. |
| Global load balancing | Azure Front Door | CloudFront + Route 53 / Global Accelerator | Front Door combines CDN + WAF + global LB in one service. AWS splits across CloudFront (CDN), Route 53 (DNS), Global Accelerator (anycast). |
| DNS | Azure DNS | Amazon Route 53 | Route 53 adds health check failover, geolocation, and latency-based routing as first-class policies. Azure DNS is simpler; Traffic Manager handles advanced routing. |
| CDN | Azure CDN | Amazon CloudFront | CloudFront integrates with AWS Shield and WAF. Azure CDN has multiple provider backends (Microsoft, Verizon, Akamai). |
| NAT | Azure NAT Gateway | AWS NAT Gateway | Same per-subnet/AZ HA pattern. Both are ~$32/month per gateway plus data processing charges. |
| Private connectivity | Azure Private Link | AWS PrivateLink | Both expose services via private IP without internet traversal. Azure Private Endpoint maps to AWS VPC Endpoint (Interface type). |
| VPN | Azure VPN Gateway | AWS Site-to-Site VPN | Both connect on-premises to cloud VNet/VPC. AWS Client VPN maps to Azure Point-to-Site VPN. |
| ExpressRoute / Direct Connect | Azure ExpressRoute | AWS Direct Connect | Dedicated private connectivity. ExpressRoute has provider ecosystem; Direct Connect has Direct Connect Gateway for multi-region. |
| DDoS protection | Azure DDoS Protection | AWS Shield (Standard + Advanced) | Shield Standard is free and automatic. Shield Advanced ($3K/month) includes DDoS Response Team — comparable to DDoS Protection Standard/Premium. |
| Network security | Network Security Groups (NSGs) | Security Groups (SGs) + NACLs | NSGs are stateful like SGs. AWS adds stateless NACLs for subnet-level deny rules. Azure uses ASG (Application Security Groups) for dynamic grouping. |
| Traffic management | Azure Traffic Manager | Route 53 routing policies | Traffic Manager uses DNS-based routing (priority, weighted, geographic). Route 53 offers the same plus alias records and health checks integrated with ALB/CloudFront. |
| Network monitoring | NSG Flow Logs | VPC Flow Logs | Both capture IP traffic metadata. Azure sends to Storage/Log Analytics; AWS sends to CloudWatch Logs or S3. |

---

## Storage

| Category | Azure Service | AWS Service | Key Difference |
|----------|---------------|-------------|----------------|
| Object storage | Azure Blob Storage | Amazon S3 | S3 has more storage classes (Glacier Instant, Intelligent-Tiering, One Zone-IA). Blob Hot/Cool/Archive maps to S3 Standard/IA/Glacier. |
| File shares (SMB/NFS) | Azure Files | Amazon EFS / FSx | EFS is elastic NFS; FSx supports Windows (SMB), Lustre, NetApp ONTAP, OpenZFS. Azure Files offers SMB and NFS. |
| Block storage | Azure Managed Disks | Amazon EBS | Both offer SSD/HDD tiers with independent IOPS scaling. EBS gp3 decouples IOPS from volume size; Azure Ultra Disk offers sub-ms latency. |
| Archive / cold storage | Azure Archive Blob | Amazon S3 Glacier | Glacier Deep Archive is cheapest long-term ($0.00099/GB). Azure Archive tier is comparable. Both have retrieval time trade-offs. |
| Data transfer appliance | Azure Data Box | AWS Snowball / Snowmobile | Physical data migration for petabyte-scale. Snowmobile is exabyte-scale truck; Data Box Heavy is 770 TB. |
| Hybrid storage | Azure StorSimple (retired) | AWS Storage Gateway | Storage Gateway provides on-prem iSCSI/NFS/SMB cache to S3. Azure replaced StorSimple with partner solutions. |
| Backup storage | Azure Backup (vault) | AWS Backup + S3 | AWS Backup is centralized cross-service backup orchestration. Azure Backup is similarly centralized with Recovery Services Vault. |

---

## Database

| Category | Azure Service | AWS Service | Key Difference |
|----------|---------------|-------------|----------------|
| Managed relational (SQL Server) | Azure SQL Database / SQL MI | Amazon RDS for SQL Server | SQL MI is closest to full SQL Server instance. RDS limits some SQL Server features (Agent, SSIS, SSRS require EC2). |
| Managed relational (PostgreSQL) | Azure Database for PostgreSQL Flexible Server | Amazon RDS for PostgreSQL / Aurora PostgreSQL | Aurora offers custom storage engine with 6-copy replication and faster failover. Azure Flexible Server supports zone-redundant HA. |
| Managed relational (MySQL) | Azure Database for MySQL Flexible Server | Amazon RDS for MySQL / Aurora MySQL | Same Aurora advantage for MySQL workloads on AWS. |
| NoSQL (document) | Azure Cosmos DB | Amazon DynamoDB | Cosmos DB offers multi-model (document, graph, column, key-value) with global distribution SLAs. DynamoDB is key-value/document with single-digit ms at any scale. |
| NoSQL (wide-column) | Azure Cosmos DB (Cassandra API) | Amazon Keyspaces | Keyspaces is serverless Cassandra-compatible. Cosmos DB Cassandra API offers global distribution. |
| In-memory cache | Azure Cache for Redis | Amazon ElastiCache (Redis/Memcached) | Both support Redis with cluster mode, persistence, and Multi-AZ. Azure Premium tier adds VNet injection and zone redundancy. |
| Data warehouse | Azure Synapse Analytics | Amazon Redshift / Redshift Serverless | Synapse combines serverless and dedicated pools. Redshift Serverless auto-scales; dedicated clusters offer RA3 with managed storage. |
| Database migration | Azure Database Migration Service | AWS Database Migration Service (DMS) | Both support homogeneous and heterogeneous migrations with ongoing replication. DMS has broader source/target engine support. |
| Search | Azure AI Search (formerly Cognitive Search) | Amazon OpenSearch Service | Both provide full-text search, faceting, and analytics. OpenSearch is open-source Elasticsearch fork. |
| Graph database | Azure Cosmos DB (Gremlin) | Amazon Neptune | Neptune supports Gremlin and SPARQL. Cosmos DB Gremlin API offers global distribution. |
| Time series | Azure Data Explorer (Kusto) | Amazon Timestream | Kusto is more mature for log analytics and time series at scale. Timestream is purpose-built for IoT/application metrics. |

---

## Identity & Access

| Category | Azure Service | AWS Service | Key Difference |
|----------|---------------|-------------|----------------|
| Identity provider | Microsoft Entra ID (Azure AD) | AWS IAM Identity Center (SSO) + IAM | Entra ID is full directory service. IAM is authorization system; Identity Center federates external IdP for human access. |
| Role-based access | Azure RBAC | AWS IAM policies + roles | Azure RBAC is role-to-scope assignment. IAM combines identity-based and resource-based policies with explicit Allow/Deny. |
| Managed identity | Managed Identity | IAM Roles (instance profile / IRSA) | Both provide credential-free service authentication. AWS IRSA (IAM Roles for Service Accounts) is Kubernetes-specific. |
| Privileged access | Entra ID PIM | AWS IAM + external PAM | PIM provides time-bound role activation with approval workflows. AWS lacks native PIM — use Identity Center permission sets or third-party PAM. |
| Secrets management | Azure Key Vault | AWS Secrets Manager + Parameter Store | Key Vault stores keys, secrets, and certificates. Secrets Manager adds automatic rotation. Parameter Store (Standard) is free for config. |
| Key management | Azure Key Vault (keys) | AWS KMS | Both support customer-managed keys (CMK), envelope encryption, and HSM-backed keys (Premium/Custom Key Store). |
| Directory sync | Entra Connect | AWS Directory Service + AD Connector | Directory Service hosts Managed Microsoft AD. AD Connector proxies to on-prem AD. Entra Connect syncs to cloud directory. |
| Conditional access | Entra ID Conditional Access | IAM Identity Center session policies + SCPs | Conditional Access evaluates signals (location, device, risk). AWS equivalent is fragmented across SCPs, permission boundaries, and session policies. |
| Multi-account / multi-subscription | Azure Management Groups | AWS Organizations + OU | Same hierarchical governance model. AWS SCPs = Azure Policy at management group scope. |
| Federation | Entra ID B2B / B2C | Amazon Cognito | Cognito handles user pools (B2C) and identity pools (AWS credential federation). Entra B2B is guest access; B2C is customer identity. |

---

## Security

| Category | Azure Service | AWS Service | Key Difference |
|----------|---------------|-------------|----------------|
| Cloud SIEM | Microsoft Sentinel | Amazon Security Hub + GuardDuty + Detective | Sentinel is unified SIEM/SOAR with KQL. AWS splits detection (GuardDuty), aggregation (Security Hub), and investigation (Detective). |
| Threat detection | Microsoft Defender for Cloud | Amazon GuardDuty | Both use ML for anomalous behavior detection. Defender covers multi-cloud; GuardDuty is AWS-native with VPC DNS log analysis. |
| WAF | Azure WAF (App Gateway / Front Door) | AWS WAF | Both support OWASP CRS managed rules, custom rules, rate limiting, and bot control. Azure bot management on Front Door Premium. |
| Vulnerability scanning | Defender Vulnerability Management | Amazon Inspector | Inspector scans EC2, ECR containers, and Lambda for CVEs. Defender integrates with MDE for hybrid coverage. |
| Compliance monitoring | Azure Policy + Regulatory Compliance | AWS Config + Audit Manager | Config tracks resource configuration drift. Audit Manager automates compliance framework assessments (SOC 2, HIPAA, PCI). |
| Encryption | Azure Key Vault + SSE | AWS KMS + SSE (S3/EBS/RDS) | Both enforce encryption at rest by default on most services. Customer-managed keys provide key rotation control and audit. |
| Certificate management | Azure Key Vault (certificates) | AWS Certificate Manager (ACM) | ACM provides free public TLS certificates with auto-renewal. Key Vault handles private CA and certificate lifecycle. |
| Security posture dashboard | Microsoft Defender for Cloud Secure Score | AWS Security Hub score | Both aggregate findings into actionable score. Defender covers Azure, AWS, GCP, and on-prem. |
| DDoS | Azure DDoS Protection | AWS Shield Advanced | Both provide always-on monitoring and attack mitigation. Shield Advanced includes cost protection during attacks. |
| Secrets rotation | Key Vault auto-rotation | Secrets Manager rotation | Both support automatic credential rotation with Lambda/Function integration. |
| Network firewall | Azure Firewall | AWS Network Firewall | Both provide stateful L3-L7 inspection, IDS/IPS, and TLS inspection. Azure Firewall Premium adds IDPS and web categories. |

---

## AI / ML

| Category | Azure Service | AWS Service | Key Difference |
|----------|---------------|-------------|----------------|
| ML platform | Azure Machine Learning | Amazon SageMaker | Both provide end-to-end ML lifecycle. SageMaker has broader built-in algorithms; Azure ML integrates with OpenAI via Azure OpenAI Service. |
| Feature store | Azure ML Feature Store | SageMaker Feature Store | Same entity-based feature management with online/offline serving. Used in GCP Enterprise Data Pipeline with Vertex AI Feature Store as well. |
| LLM / generative AI | Azure OpenAI Service | Amazon Bedrock | Azure OpenAI provides GPT models with enterprise compliance. Bedrock offers multi-model access (Anthropic, Meta, Mistral, Amazon Titan). |
| Cognitive services | Azure AI Services (Speech, Vision, Language) | Amazon Rekognition, Comprehend, Transcribe, Polly, Textract | Both offer pre-built AI APIs. Azure bundles under unified AI Services; AWS offers individual services. |
| Document intelligence | Azure AI Document Intelligence | Amazon Textract | Both extract text, tables, and forms from documents. Document Intelligence adds custom model training for domain-specific layouts. |
| Vector search | Azure AI Search (vector) | OpenSearch Service (k-NN) / Aurora pgvector | Multiple AWS options for vector similarity. Azure AI Search integrates vector and keyword in one index. |
| ML pipeline orchestration | Azure ML Pipelines | SageMaker Pipelines | Both provide DAG-based ML workflow orchestration. GCP Vertex AI Pipelines (KFP) is the third platform equivalent. |
| Model monitoring | Azure ML Model Monitor | SageMaker Model Monitor | Both detect data drift, model drift, and quality degradation in production. |
| AI search / RAG | Azure AI Search + Azure OpenAI | Amazon Kendra + Bedrock Knowledge Bases | Kendra is enterprise search; Knowledge Bases provide RAG with vector storage. Azure combines Search + OpenAI for RAG patterns. |

---

## Monitoring

| Category | Azure Service | AWS Service | Key Difference |
|----------|---------------|-------------|----------------|
| Metrics | Azure Monitor Metrics | Amazon CloudWatch Metrics | Both collect namespace-based metrics with dimensions. CloudWatch has more AWS service integrations natively. |
| Log aggregation | Azure Monitor Logs (Log Analytics) | Amazon CloudWatch Logs | Log Analytics uses KQL; CloudWatch Logs uses Insights query language. Both support structured and unstructured logs. |
| Distributed tracing | Application Insights | AWS X-Ray | Both provide request tracing across services. Application Insights integrates deeply with .NET; X-Ray supports broader polyglot via SDK. |
| Dashboards | Azure Monitor Workbooks / Grafana | Amazon CloudWatch Dashboards | AWS recently added Amazon Managed Grafana. Azure has native Workbooks and Managed Grafana support. |
| Alerting | Azure Monitor Alerts | Amazon CloudWatch Alarms | Both support metric, log, and activity-based alerts with SNS/Action Groups notification. |
| Application performance | Application Insights (APM) | CloudWatch Application Signals | Application Insights is more mature for deep APM. Application Signals is newer, integrated with X-Ray. |
| Network monitoring | Azure Network Watcher | VPC Reachability Analyzer + Flow Logs | Network Watcher provides packet capture, connection troubleshoot, and topology. AWS Reachability Analyzer models network paths. |
| Synthetic monitoring | Azure Monitor Availability Tests | CloudWatch Synthetics (Canaries) | Both run scheduled tests from global probe locations. Canaries support scripted browser and API tests. |
| On-call / incident | Azure Monitor Alert → Logic Apps / PagerDuty | CloudWatch Alarm → SNS → PagerDuty / Incident Manager | AWS Incident Manager provides on-call scheduling natively. Azure typically integrates via Action Groups. |
| Service health | Azure Service Health | AWS Health Dashboard + Personal Health Dashboard | Both notify of platform events affecting your resources. Personal/Service Health is account-specific. |

---

## Integration

| Category | Azure Service | AWS Service | Key Difference |
|----------|---------------|-------------|----------------|
| Message queue | Azure Service Bus | Amazon SQS | Both provide durable message queuing. Service Bus adds topics/subscriptions (pub/sub) in one service; AWS splits SQS (queue) and SNS (pub/sub). |
| Pub/sub messaging | Azure Service Bus Topics / Event Grid | Amazon SNS | Event Grid is event-driven (push, reactive); SNS is notification service with fan-out. Event Grid integrates with Azure services natively. |
| Event streaming | Azure Event Hubs | Amazon Kinesis Data Streams | Event Hubs supports Kafka protocol. Kinesis provides shards with ordered per-key delivery. Both handle high-throughput event ingestion. |
| Event routing | Azure Event Grid | Amazon EventBridge | Both route events from sources to targets with filtering and schema registry. EventBridge adds SaaS partner event buses. |
| API management | Azure API Management (APIM) | Amazon API Gateway | APIM includes developer portal, policy engine, and monetization. API Gateway is lighter — routing, throttling, and auth. |
| Workflow orchestration | Azure Logic Apps | AWS Step Functions | Logic Apps is low-code with 400+ connectors. Step Functions is code-first state machine (JSON ASL). |
| Service integration | Azure Service Bus + Logic Apps | Amazon MQ + EventBridge Pipes | Amazon MQ is managed message broker (ActiveMQ/RabbitMQ) for legacy JMS workloads common in ERP. |
| ETL / data integration | Azure Data Factory | AWS Glue | Data Factory is primarily orchestration with mapping data flows. Glue is Spark-based with built-in data catalog (Hive Metastore compatible). |
| File transfer | Azure SFTP (Blob) | AWS Transfer Family | Both provide managed SFTP/FTPS/FTP to object storage. Used for ERP batch file exchange (Sage 100 exports). |

---

## DevOps

| Category | Azure Service | AWS Service | Key Difference |
|----------|---------------|-------------|----------------|
| CI/CD | Azure DevOps Pipelines / GitHub Actions | AWS CodePipeline + CodeBuild | CodePipeline integrates with AWS services natively. Azure DevOps provides boards, repos, artifacts, and pipelines in one suite. |
| Infrastructure as Code | Bicep / ARM Templates / Terraform | Terraform / CloudFormation / CDK | This project uses Terraform (multi-cloud portable). CloudFormation is AWS-native with same-day resource support. CDK generates CloudFormation from code. |
| Container registry | Azure Container Registry (ACR) | Amazon ECR | Both provide private Docker/OCI registries with vulnerability scanning and geo-replication. |
| Artifact storage | Azure Artifacts | Amazon CodeArtifact | CodeArtifact supports npm, pip, Maven, NuGet with upstream proxy. Azure Artifacts integrates with DevOps pipelines. |
| Configuration management | Azure Automation (DSC) | AWS Systems Manager (State Manager) | Both enforce desired state configuration on fleets. SSM State Manager uses CLI/document-based configs. |
| GitOps | Azure Arc-enabled GitOps (Flux) | Amazon EKS GitOps (Flux/Argo CD) | Both deploy Flux or Argo CD for Kubernetes GitOps. AWS provides managed Flux add-on for EKS. |
| Deployment management | Azure Deployment Environments | AWS CodeDeploy | CodeDeploy handles rolling, blue/green, and in-place deployments for EC2, Lambda, and ECS. |
| Policy as code | Azure Policy | AWS CloudFormation Guard / OPA | Azure Policy uses JSON definitions with deny/audit effects. Guard validates CloudFormation/Terraform templates pre-deploy. |
| Secrets in CI/CD | Azure Key Vault + DevOps variable groups | AWS Secrets Manager + CodeBuild env | Both inject secrets at pipeline runtime without persisting in code. |
| Monitoring CI/CD | Azure DevOps Analytics | AWS CodePipeline + CloudWatch | Pipeline execution metrics, failure rates, and deployment frequency map to DORA metrics on both platforms. |

---

## Services Used in This Project — Quick Reference

| Layer | AWS (deployed) | Azure (equivalent) |
|-------|----------------|---------------------|
| DNS | Route 53 | Azure DNS + Traffic Manager |
| CDN | CloudFront (optional) | Azure CDN / Front Door |
| WAF | AWS WAF | Azure WAF on App Gateway |
| Load balancer | ALB | Application Gateway v2 |
| Compute | EC2 ASG | VMSS with zone redundancy |
| Session cache | ElastiCache Redis | Azure Cache for Redis |
| Database | RDS Multi-AZ PostgreSQL | Azure SQL / PostgreSQL Flexible Server |
| Read replica | RDS Read Replica | Azure SQL read scale-out |
| Query cache | ElastiCache Redis | Azure Cache for Redis |
| Network | VPC (3-tier subnets) | VNet (hub-spoke or flat) |
| NAT | NAT Gateway (per AZ) | NAT Gateway (per subnet/AZ) |
| Encryption | KMS CMK | Key Vault keys |
| Secrets | Secrets Manager | Key Vault secrets |
| Monitoring | CloudWatch | Azure Monitor |
| Admin access | SSM Session Manager | Bastion + Run Command |
| IaC | Terraform | Bicep / Terraform |

---

## Architect's Framing — The Multi-Cloud Trilogy

> *When I design architecture, I do not start with "what AWS services exist?" I start with "what layers does this workload need?" — presentation, application, data, identity, observability — and then map each layer to the best-fit service on each platform. The mapping documents are not translation tables for tourists. They are the reference library that proves the design thinking is platform-agnostic and the service vocabulary transfers in days.*

**The trilogy:**

1. **Azure ↔ AWS** (this document) — enterprise three-tier, security, governance, ERP workloads
2. **Azure ↔ GCP** — data platform, ML pipelines, feature stores ([GCP Enterprise Data Pipeline](../../gcp-enterprise-data-pipeline/docs/multi-cloud-comparison.md))
3. **GCP ↔ AWS** — cross-reference for data/ML services that span both platforms

In an interview, when asked "Are you an Azure person or an AWS person?" — the answer is: *"I'm an architect who holds Azure at Expert level and extends that judgment to AWS and GCP. These three mapping documents are the proof. The ERP ran on-premises for three years; the cloud platform is an implementation detail."*

---

## Related Documents

| Document | Purpose |
|----------|---------|
| [`three-tier-design.md`](three-tier-design.md) | Architecture with per-component Azure equivalents |
| [`well-architected-review.md`](well-architected-review.md) | WAF pillar comparison (5 vs 6 pillars) |
| [`../portfolio/interview-talk-track.md`](../portfolio/interview-talk-track.md) | Interview framing for multi-cloud questions |
| [GCP multi-cloud comparison](../../gcp-enterprise-data-pipeline/docs/multi-cloud-comparison.md) | Azure ↔ GCP mapping (trilogy Part 2) |
