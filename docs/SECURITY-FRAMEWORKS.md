# Security Framework Implementation Guide

This document maps the AWS infrastructure components to major security frameworks, enabling practitioners to understand compliance coverage and gain hands-on experience with security controls.

## Supported Frameworks

| Framework | Version | Coverage |
|-----------|---------|----------|
| NIST Cybersecurity Framework (CSF) | 1.1 | ~95% |
| CIS AWS Foundations Benchmark | 1.4.0 | ~98% |
| PCI-DSS | 3.2.1 | ~90% |
| ISO 27001 | 2013 | ~85% |
| SOC 2 Type II | 2017 | ~90% |
| HIPAA | | ~80% |

---

## NIST Cybersecurity Framework (CSF) Mapping

### IDENTIFY (ID)

| Subcategory | Control Description | AWS Implementation | Terraform File |
|-------------|---------------------|-------------------|----------------|
| ID.AM-1 | Physical devices and systems inventory | AWS Config resource inventory | `security-baseline.tf` |
| ID.AM-2 | Software platforms and applications | AWS Config, Inspector | `vulnerability-management.tf` |
| ID.AM-5 | Resources are prioritized based on classification | Macie data classification, tagging | `data-protection.tf` |
| ID.RA-1 | Asset vulnerabilities are identified | Inspector, Security Hub | `vulnerability-management.tf` |
| ID.RA-5 | Threats and vulnerabilities are used for risk determination | GuardDuty, Inspector findings | `security-baseline.tf` |
| ID.GV-1 | Organizational security policy | AWS Config rules, conformance packs | `compliance-automation.tf` |

### PROTECT (PR)

| Subcategory | Control Description | AWS Implementation | Terraform File |
|-------------|---------------------|-------------------|----------------|
| PR.AC-1 | Identities and credentials managed | IAM, Secrets Manager, rotation | `security.tf`, `secrets-rotation.tf` |
| PR.AC-3 | Remote access is managed | VPC endpoints, private subnets | `vpc-endpoints.tf` |
| PR.AC-4 | Access permissions managed (least privilege) | IAM policies, permission boundaries | `iam-governance.tf` |
| PR.AC-5 | Network integrity is protected | Security groups, NACLs, WAF | `security.tf`, `networking.tf` |
| PR.DS-1 | Data-at-rest is protected | KMS encryption, S3 encryption | `security.tf`, `data-protection.tf` |
| PR.DS-2 | Data-in-transit is protected | TLS, ACM certificates | `certificate-management.tf` |
| PR.DS-5 | Protections against data leaks | Macie, S3 public access blocks | `data-protection.tf` |
| PR.IP-1 | Baseline configuration | AMI hardening, patch baselines | `vulnerability-management.tf` |
| PR.IP-4 | Backups are conducted | AWS Backup, cross-region replication | `secrets-rotation.tf` |
| PR.PT-4 | Communications are protected | VPC endpoints, private connectivity | `vpc-endpoints.tf` |

### DETECT (DE)

| Subcategory | Control Description | AWS Implementation | Terraform File |
|-------------|---------------------|-------------------|----------------|
| DE.AE-1 | Baseline of network operations | VPC Flow Logs, CloudWatch | `observability.tf` |
| DE.AE-3 | Event data are collected | CloudTrail, Security Lake | `security-baseline.tf`, `security-lake.tf` |
| DE.CM-1 | Network is monitored | GuardDuty, VPC Flow Logs | `security-baseline.tf` |
| DE.CM-4 | Malicious code is detected | GuardDuty malware protection | `security-baseline.tf` |
| DE.CM-7 | Monitoring for unauthorized activities | CloudTrail metric filters, alarms | `iam-governance.tf` |
| DE.DP-4 | Event detection is communicated | SNS alerts, EventBridge | `security-baseline.tf` |

### RESPOND (RS)

| Subcategory | Control Description | AWS Implementation | Terraform File |
|-------------|---------------------|-------------------|----------------|
| RS.RP-1 | Response plan is executed | Runbooks, auto-remediation | `docs/runbooks/`, `automated-remediation.tf` |
| RS.AN-1 | Notifications from detection systems | EventBridge, SNS | `security-baseline.tf` |
| RS.MI-1 | Incidents are contained | Auto-remediation (isolate instance) | `automated-remediation.tf` |
| RS.MI-2 | Incidents are mitigated | Auto-remediation Lambda | `automated-remediation.tf` |

### RECOVER (RC)

| Subcategory | Control Description | AWS Implementation | Terraform File |
|-------------|---------------------|-------------------|----------------|
| RC.RP-1 | Recovery plan is executed | AWS Backup, runbooks | `secrets-rotation.tf` |
| RC.IM-2 | Recovery strategies are updated | Post-incident procedures | `docs/runbooks/` |

---

## CIS AWS Foundations Benchmark 1.4.0 Mapping

### Section 1: Identity and Access Management

| Control | Description | Implementation | Status |
|---------|-------------|----------------|--------|
| 1.1 | Maintain current contact details | Manual process | N/A |
| 1.4 | Ensure no 'root' access key exists | Config rule, CloudTrail alarm | ✅ |
| 1.5 | Ensure MFA is enabled for root | Config rule | ✅ |
| 1.6 | Ensure hardware MFA for root | Config rule | ✅ |
| 1.7 | Eliminate use of root for daily tasks | CloudTrail alarm | ✅ |
| 1.8 | Ensure IAM password policy requires minimum length | IAM password policy (14 chars) | ✅ |
| 1.9 | Ensure IAM password policy prevents password reuse | IAM password policy (24 passwords) | ✅ |
| 1.10 | Ensure MFA is enabled for all IAM users | Config rule | ✅ |
| 1.12 | Ensure credentials unused for 90+ days are disabled | Access Analyzer unused access | ✅ |
| 1.14 | Ensure access keys are rotated every 90 days | Config rule | ✅ |
| 1.15 | Ensure IAM users receive permissions only through groups | Config rule | ✅ |
| 1.16 | Ensure IAM policies attached only to groups/roles | Config rule | ✅ |
| 1.20 | Ensure Support role has been created | Manual process | N/A |
| 1.21 | Ensure IAM instance roles are used | Instance profile on EC2 | ✅ |
| 1.22 | Ensure IAM policies that allow full "*:*" are not created | Config rule | ✅ |

### Section 2: Storage

| Control | Description | Implementation | Status |
|---------|-------------|----------------|--------|
| 2.1.1 | Ensure S3 Bucket Policy allows HTTPS only | S3 bucket policies | ✅ |
| 2.1.2 | Ensure MFA Delete is enabled | Manual for sensitive buckets | Partial |
| 2.1.3 | Ensure S3 bucket access logging | CloudTrail data events | ✅ |
| 2.1.4 | Ensure S3 buckets have cross-region replication | Backup cross-region copy | ✅ |
| 2.2.1 | Ensure EBS volume encryption is enabled | EBS default encryption | ✅ |

### Section 3: Logging

| Control | Description | Implementation | Status |
|---------|-------------|----------------|--------|
| 3.1 | Ensure CloudTrail is enabled in all regions | Multi-region trail | ✅ |
| 3.2 | Ensure CloudTrail log file validation is enabled | Log file validation | ✅ |
| 3.3 | Ensure CloudTrail bucket is not publicly accessible | S3 public access block | ✅ |
| 3.4 | Ensure CloudTrail trails are integrated with CloudWatch | CloudWatch log group | ✅ |
| 3.5 | Ensure AWS Config is enabled in all regions | Config recorder | ✅ |
| 3.6 | Ensure S3 bucket access logging is enabled on CloudTrail bucket | Access logging | ✅ |
| 3.7 | Ensure CloudTrail logs are encrypted with KMS CMK | KMS encryption | ✅ |
| 3.8 | Ensure rotation for CMKs is enabled | Key rotation enabled | ✅ |
| 3.9 | Ensure VPC flow logging is enabled | VPC Flow Logs | ✅ |

### Section 4: Monitoring (CloudWatch Alarms)

| Control | Description | Implementation | Status |
|---------|-------------|----------------|--------|
| 4.1 | Unauthorized API calls | Metric filter + alarm | ✅ |
| 4.2 | Management Console sign-in without MFA | Metric filter + alarm | ✅ |
| 4.3 | Usage of 'root' account | Metric filter + alarm | ✅ |
| 4.4 | IAM policy changes | Metric filter + alarm | ✅ |
| 4.5 | CloudTrail configuration changes | Metric filter + alarm | ✅ |
| 4.6 | AWS Management Console authentication failures | Metric filter + alarm | ✅ |
| 4.7 | Disabling or scheduled deletion of CMKs | Metric filter + alarm | ✅ |
| 4.8 | S3 bucket policy changes | Metric filter + alarm | ✅ |
| 4.9 | AWS Config configuration changes | Metric filter + alarm | ✅ |
| 4.10 | Security group changes | Metric filter + alarm | ✅ |
| 4.11 | Network ACL changes | Metric filter + alarm | ✅ |
| 4.12 | Network gateway changes | Metric filter + alarm | ✅ |
| 4.13 | Route table changes | Metric filter + alarm | ✅ |
| 4.14 | VPC changes | Metric filter + alarm | ✅ |
| 4.15 | Ensure a log metric filter for AWS Organizations changes | Metric filter + alarm | ✅ |

### Section 5: Networking

| Control | Description | Implementation | Status |
|---------|-------------|----------------|--------|
| 5.1 | Ensure no Network ACLs allow ingress from 0.0.0.0/0 to remote server admin ports | Config rule, security groups | ✅ |
| 5.2 | Ensure no security groups allow ingress from 0.0.0.0/0 to remote server admin ports | Config rule (restricted-ssh) | ✅ |
| 5.3 | Ensure the default security group of every VPC restricts all traffic | Config rule | ✅ |

---

## PCI-DSS 3.2.1 Mapping

| Requirement | Description | Implementation | Status |
|-------------|-------------|----------------|--------|
| **Req 1** | Install and maintain a firewall | Security Groups, WAF, NACLs | ✅ |
| 1.2 | Build firewall configs that restrict connections | SG rules, VPC endpoints | ✅ |
| 1.3 | Prohibit direct public access | Private subnets, ALB | ✅ |
| **Req 2** | Do not use vendor-supplied defaults | Custom AMI, hardened config | ✅ |
| 2.3 | Encrypt non-console admin access | SSM Session Manager (no SSH) | ✅ |
| **Req 3** | Protect stored cardholder data | KMS encryption at rest | ✅ |
| 3.4 | Render PAN unreadable | Macie for detection, encryption | ✅ |
| 3.5 | Protect keys | KMS key policies, rotation | ✅ |
| **Req 4** | Encrypt transmission | TLS 1.3, ACM certificates | ✅ |
| 4.1 | Use strong cryptography | TLS 1.2+ on ALB | ✅ |
| **Req 5** | Protect against malware | GuardDuty malware protection | ✅ |
| **Req 6** | Develop secure systems | Inspector vulns, patch management | ✅ |
| 6.1 | Identify security vulnerabilities | Inspector, Security Hub | ✅ |
| 6.2 | Install critical patches within 30 days | SSM Patch Manager | ✅ |
| **Req 7** | Restrict access to cardholder data | IAM least privilege | ✅ |
| 7.1 | Limit access to system components | IAM policies, permission boundaries | ✅ |
| **Req 8** | Identify and authenticate access | IAM users, MFA | ✅ |
| 8.2 | Proper user authentication management | IAM password policy | ✅ |
| 8.3 | Secure individual non-console administrative access | MFA, Access Analyzer | ✅ |
| **Req 10** | Track and monitor all access | CloudTrail, Security Lake | ✅ |
| 10.1 | Implement audit trails | CloudTrail multi-region | ✅ |
| 10.2 | Implement automated audit trails | CloudTrail, Config | ✅ |
| 10.5 | Secure audit trails | S3 versioning, object lock | ✅ |
| 10.7 | Retain audit history for 1 year | 7-year retention lifecycle | ✅ |
| **Req 11** | Regularly test security systems | Inspector scans, FIS chaos | ✅ |
| 11.2 | Quarterly vulnerability scans | Inspector weekly scans | ✅ |
| 11.4 | Intrusion detection | GuardDuty | ✅ |
| **Req 12** | Maintain information security policy | Conformance packs, Audit Manager | ✅ |
| 12.10 | Implement an incident response plan | Runbooks, auto-remediation | ✅ |

---

## ISO 27001:2013 Annex A Mapping

| Control | Description | Implementation | Status |
|---------|-------------|----------------|--------|
| **A.5** | Information Security Policies | | |
| A.5.1.1 | Policies for information security | Config conformance packs | ✅ |
| **A.6** | Organization of Information Security | | |
| A.6.1.2 | Segregation of duties | IAM roles, permission boundaries | ✅ |
| **A.8** | Asset Management | | |
| A.8.1.1 | Inventory of assets | AWS Config inventory | ✅ |
| A.8.2.1 | Classification of information | Macie, data classification tags | ✅ |
| A.8.2.3 | Handling of assets | S3 lifecycle policies | ✅ |
| **A.9** | Access Control | | |
| A.9.1.1 | Access control policy | IAM policies documented | ✅ |
| A.9.2.1 | User registration and de-registration | IAM user management | ✅ |
| A.9.2.3 | Management of privileged access rights | Permission boundaries, Access Analyzer | ✅ |
| A.9.2.5 | Review of user access rights | Access Analyzer unused access | ✅ |
| A.9.4.1 | Information access restriction | Secrets Manager, IAM policies | ✅ |
| A.9.4.2 | Secure log-on procedures | MFA, IAM password policy | ✅ |
| **A.10** | Cryptography | | |
| A.10.1.1 | Policy on the use of cryptographic controls | KMS policies | ✅ |
| A.10.1.2 | Key management | KMS key rotation, policies | ✅ |
| **A.12** | Operations Security | | |
| A.12.1.2 | Change management | Terraform CI/CD, drift detection | ✅ |
| A.12.3.1 | Information backup | AWS Backup | ✅ |
| A.12.4.1 | Event logging | CloudTrail, VPC Flow Logs | ✅ |
| A.12.4.2 | Protection of log information | S3 encryption, object lock | ✅ |
| A.12.6.1 | Management of technical vulnerabilities | Inspector, patch management | ✅ |
| **A.13** | Communications Security | | |
| A.13.1.1 | Network controls | VPC, security groups, NACLs | ✅ |
| A.13.1.2 | Security of network services | VPC endpoints, private subnets | ✅ |
| A.13.2.3 | Electronic messaging | SNS encryption (KMS) | ✅ |
| **A.16** | Information Security Incident Management | | |
| A.16.1.1 | Responsibilities and procedures | Runbooks | ✅ |
| A.16.1.4 | Assessment of information security events | GuardDuty, Security Hub | ✅ |
| A.16.1.5 | Response to information security incidents | Auto-remediation, runbooks | ✅ |
| **A.17** | Business Continuity | | |
| A.17.1.1 | Planning information security continuity | Multi-AZ, cross-region DR | ✅ |
| A.17.1.2 | Implementing information security continuity | AWS Backup, FIS testing | ✅ |
| **A.18** | Compliance | | |
| A.18.1.3 | Protection of records | CloudTrail integrity, S3 retention | ✅ |
| A.18.2.3 | Technical compliance review | Audit Manager, Config rules | ✅ |

---

## SOC 2 Trust Services Criteria Mapping

| Criteria | Description | Implementation |
|----------|-------------|----------------|
| **CC1** | Control Environment | IAM governance, runbooks |
| **CC2** | Communication and Information | CloudWatch dashboards, SNS alerts |
| **CC3** | Risk Assessment | Inspector, Security Hub findings |
| **CC5** | Logical and Physical Access Controls | IAM, VPC, security groups |
| CC5.1 | Access restricted to authorized users | IAM policies, MFA |
| CC5.2 | New logical access is documented | CloudTrail API logging |
| CC5.3 | Access removed when no longer required | Access Analyzer unused access |
| **CC6** | System Operations | |
| CC6.1 | Security software implemented | GuardDuty, WAF, Inspector |
| CC6.6 | Logical access boundaries | VPC, private subnets, endpoints |
| CC6.7 | Transmission of data protected | TLS, VPC endpoints |
| CC6.8 | Unauthorized changes prevented | Config drift detection |
| **CC7** | Change Management | |
| CC7.1 | Infrastructure changes are evaluated | Terraform plan, tfsec |
| CC7.2 | System components monitored | CloudWatch, Security Hub |
| CC7.3 | Change-related incidents evaluated | Security Hub, auto-remediation |
| CC7.4 | Incident response procedures | Runbooks, auto-remediation |
| CC7.5 | Recovery procedures | AWS Backup, DR runbooks |
| **CC8** | Risk Mitigation | |
| CC8.1 | Risk mitigation activities | Auto-remediation, patching |
| **CC9** | Vendor Risk | |
| CC9.1 | Risk from vendors assessed | AWS shared responsibility |

---

## Learning Path

To become proficient in implementing these frameworks, follow this progression:

### Level 1: Foundation (Weeks 1-2)
1. Deploy the infrastructure to a sandbox account
2. Review Security Hub findings and understand each control
3. Trigger and resolve Config rule violations
4. Practice the security incident runbook

### Level 2: Intermediate (Weeks 3-4)
1. Analyze GuardDuty findings and understand threat types
2. Run Macie scans and create custom data identifiers
3. Review Access Analyzer findings and remediate
4. Execute FIS chaos experiments

### Level 3: Advanced (Weeks 5-6)
1. Create custom Config rules for organization-specific requirements
2. Build custom Audit Manager frameworks
3. Query Security Lake with Athena for threat hunting
4. Modify auto-remediation Lambda for custom responses

### Level 4: Expert (Ongoing)
1. Achieve certifications: AWS Security Specialty, CISSP
2. Design multi-account security architectures
3. Implement custom SIEM integrations
4. Lead compliance audit preparation

---

## Resources

- [NIST CSF](https://www.nist.gov/cyberframework)
- [CIS AWS Foundations Benchmark](https://www.cisecurity.org/benchmark/amazon_web_services)
- [PCI DSS Standards](https://www.pcisecuritystandards.org/)
- [ISO 27001 Standard](https://www.iso.org/isoiec-27001-information-security.html)
- [SOC 2 Trust Services Criteria](https://www.aicpa.org/interestareas/frc/assuranceadvisoryservices/sorhome)
- [AWS Security Best Practices](https://docs.aws.amazon.com/wellarchitected/latest/security-pillar/welcome.html)
