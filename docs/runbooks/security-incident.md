# Runbook: Security Incident Response

**Severity:** Critical  
**Last Updated:** June 2026  
**Owner:** Dr. Tatianna Gilliam

---

## Overview

This runbook covers response to security findings from GuardDuty, Security Hub, and other detection systems.

**Response Time:** Immediate for Critical/High findings

---

## Alert Sources

| Source | Alert Type | SNS Topic |
|--------|------------|-----------|
| GuardDuty | Threat detection (severity ≥ 4) | `erp-multi-tier-prod-security-alerts` |
| Security Hub | CIS/PCI-DSS findings (CRITICAL/HIGH) | `erp-multi-tier-prod-security-alerts` |
| CloudTrail | Root account usage, IAM changes | `erp-multi-tier-prod-security-alerts` |
| AWS Config | Compliance drift | `erp-multi-tier-prod-ops-alerts` |

---

## Severity Classification

| GuardDuty Severity | Classification | Response Time |
|--------------------|----------------|---------------|
| 7.0 - 8.9 | High | 1 hour |
| 4.0 - 6.9 | Medium | 4 hours |
| 1.0 - 3.9 | Low | 24 hours |

| Security Hub Label | Response Time |
|--------------------|---------------|
| CRITICAL | Immediate |
| HIGH | 1 hour |
| MEDIUM | 24 hours |
| LOW | Weekly review |

---

## Response Procedures

### 1. Initial Triage (0-15 minutes)

```bash
# Get GuardDuty finding details
aws guardduty list-findings \
  --detector-id <detector-id> \
  --finding-criteria '{"Criterion":{"severity":{"Gte":4}}}' \
  --sort-criteria '{"AttributeName":"severity","OrderBy":"DESC"}'

# Get finding details
aws guardduty get-findings \
  --detector-id <detector-id> \
  --finding-ids <finding-id>

# Get Security Hub findings
aws securityhub get-findings \
  --filters '{"SeverityLabel":[{"Value":"CRITICAL","Comparison":"EQUALS"}]}'
```

### 2. Common Finding Types & Response

#### Cryptocurrency Mining (GuardDuty: CryptoCurrency)

**Severity:** High  
**Immediate Actions:**

```bash
# 1. Identify affected instance
aws guardduty get-findings --finding-ids <finding-id> \
  --query 'Findings[0].Resource.InstanceDetails.InstanceId'

# 2. Isolate instance (remove from ASG, restrict SG)
aws ec2 modify-instance-attribute \
  --instance-id <instance-id> \
  --groups <isolation-sg-id>

# 3. Stop instance (preserve for forensics)
aws ec2 stop-instances --instance-ids <instance-id>

# 4. Create snapshot for forensic analysis
aws ec2 create-snapshot \
  --volume-id <volume-id> \
  --description "Forensic snapshot - incident $(date +%Y%m%d)"

# 5. Review how instance was compromised
# - Check CloudTrail for suspicious API calls
# - Review instance connect logs
# - Check for exposed credentials
```

#### Unauthorized API Calls (CloudTrail)

**Severity:** Medium to High  
**Immediate Actions:**

```bash
# 1. Identify the principal making calls
aws cloudtrail lookup-events \
  --lookup-attributes AttributeKey=EventName,AttributeValue=<event-name> \
  --start-time $(date -d '1 hour ago' --iso-8601=seconds)

# 2. If access key compromised, disable immediately
aws iam update-access-key \
  --user-name <user-name> \
  --access-key-id <access-key-id> \
  --status Inactive

# 3. Rotate credentials
aws iam create-access-key --user-name <user-name>
# Delete old key after applications updated

# 4. Review what actions were taken with compromised credentials
aws cloudtrail lookup-events \
  --lookup-attributes AttributeKey=AccessKeyId,AttributeValue=<access-key-id>
```

#### Root Account Usage

**Severity:** Critical  
**Immediate Actions:**

1. **Verify legitimacy** — Contact account owner immediately
2. **If unauthorized:**
   ```bash
   # Enable MFA if not enabled (via console)
   # Rotate root credentials
   # Review all root activity in CloudTrail
   ```
3. **Create incident ticket** regardless of legitimacy

#### Security Group Changes

**Severity:** Medium  
**Immediate Actions:**

```bash
# 1. Review the change
aws cloudtrail lookup-events \
  --lookup-attributes AttributeKey=EventName,AttributeValue=AuthorizeSecurityGroupIngress

# 2. If unauthorized, revert
aws ec2 revoke-security-group-ingress \
  --group-id <sg-id> \
  --protocol tcp \
  --port <port> \
  --cidr <cidr>

# 3. Review who made the change
# 4. Verify Terraform state matches actual state
terraform plan
```

### 3. Containment

For compromised resources:

```bash
# Create isolation security group (no ingress/egress)
aws ec2 create-security-group \
  --group-name incident-isolation \
  --description "Incident isolation - no traffic" \
  --vpc-id <vpc-id>

# Apply to compromised instance
aws ec2 modify-instance-attribute \
  --instance-id <instance-id> \
  --groups <isolation-sg-id>
```

### 4. Evidence Collection

```bash
# Export CloudTrail logs for incident timeframe
aws s3 cp s3://<cloudtrail-bucket>/AWSLogs/<account-id>/CloudTrail/<region>/<year>/<month>/<day>/ \
  ./incident-logs/ --recursive

# Export VPC Flow Logs
aws logs filter-log-events \
  --log-group-name /aws/vpc/erp-multi-tier-prod-flow-logs \
  --start-time $(date -d '2 hours ago' +%s000) \
  --end-time $(date +%s000)

# Snapshot compromised volumes
aws ec2 create-snapshot \
  --volume-id <volume-id> \
  --description "Forensic - incident $(date +%Y%m%d)" \
  --tag-specifications 'ResourceType=snapshot,Tags=[{Key=Incident,Value=true}]'
```

### 5. Remediation

After containment and evidence collection:

1. **Terminate compromised instances** (ASG will replace)
2. **Rotate all potentially exposed credentials**
3. **Patch vulnerabilities** that allowed compromise
4. **Update security groups/NACLs** if needed
5. **Run Config rules** to verify compliance

```bash
# Force Config rule evaluation
aws configservice start-config-rules-evaluation \
  --config-rule-names erp-multi-tier-prod-encrypted-volumes \
    erp-multi-tier-prod-restricted-ssh
```

---

## Escalation Matrix

| Finding Type | Escalation Path |
|--------------|-----------------|
| Active compromise | Security team + AWS Support (if needed) |
| Credential exposure | Security team + affected application owners |
| Compliance violation | Security team + Compliance |
| Data exfiltration | Security team + Legal + Executive |

---

## Post-Incident

1. **Create incident report** with timeline
2. **Update detection rules** if gaps identified
3. **Conduct lessons learned** session
4. **Update runbooks** based on findings
5. **Review and update IAM policies** if needed
6. **Consider additional monitoring** for similar threats

---

## Suppressing False Positives

```bash
# Archive GuardDuty finding (suppress future alerts for same pattern)
aws guardduty archive-findings \
  --detector-id <detector-id> \
  --finding-ids <finding-id>

# Create suppression filter for known patterns
aws guardduty create-filter \
  --detector-id <detector-id> \
  --name "Suppress known scanner" \
  --finding-criteria '{"Criterion":{"service.action.networkConnectionAction.remoteIpDetails.ipAddressV4":{"Eq":["<known-scanner-ip>"]}}}' \
  --action ARCHIVE
```

---

## Related Runbooks

- [Cost Alert Response](cost-alert.md) — May indicate cryptomining
- [ASG Recovery](asg-recovery.md) — Replacing compromised instances

---

## Azure Equivalent

| AWS | Azure |
|-----|-------|
| GuardDuty | Microsoft Defender for Cloud |
| Security Hub | Microsoft Defender for Cloud (unified view) |
| CloudTrail | Azure Activity Log |
| AWS Config | Azure Policy |
| IAM Access Analyzer | Azure AD Access Reviews |
