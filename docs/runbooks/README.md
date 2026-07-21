# Operational Runbooks

**Dr. Tatianna Gilliam** | Cloud & AI Architect

Incident response and operational procedures for the AWS Multi-Tier ERP Architecture.

---

## Runbook Index

| Runbook | Scenario | Severity |
|---------|----------|----------|
| [RDS Failover](rds-failover.md) | RDS Multi-AZ failover testing and recovery | High |
| [ASG Instance Recovery](asg-recovery.md) | EC2 instance failures and ASG self-healing | Medium |
| [Redis Failover](redis-failover.md) | ElastiCache failover and session recovery | Medium |
| [Security Incident](security-incident.md) | GuardDuty findings and security response | Critical |
| [Cost Alert Response](cost-alert.md) | Budget alerts and cost anomaly investigation | Medium |
| [Scaling Events](scaling-events.md) | Auto-scaling troubleshooting | Low |
| [Certificate Rotation](certificate-rotation.md) | ALB certificate renewal | High |

---

## Quick Reference

### Emergency Contacts

| Role | Contact |
|------|---------|
| On-Call Engineer | PagerDuty rotation |
| Cloud Architect | Dr. Tatianna Gilliam |
| AWS Support | Enterprise Support (if applicable) |

### Key AWS Resources

```bash
# Get current infrastructure state
terraform -chdir=infrastructure output

# Check ALB health
aws elbv2 describe-target-health \
  --target-group-arn $(terraform -chdir=infrastructure output -raw alb_target_group_arn)

# Check ASG status
aws autoscaling describe-auto-scaling-groups \
  --auto-scaling-group-names $(terraform -chdir=infrastructure output -raw asg_name)

# Check RDS status
aws rds describe-db-instances \
  --db-instance-identifier $(terraform -chdir=infrastructure output -raw rds_identifier)
```

### Dashboards

- **CloudWatch Dashboard:** `erp-multi-tier-prod-golden-signals`
- **Security Hub:** AWS Console → Security Hub → Findings
- **GuardDuty:** AWS Console → GuardDuty → Findings
- **Cost Explorer:** AWS Console → Cost Management → Cost Explorer

---

## Incident Severity Levels

| Level | Description | Response Time | Examples |
|-------|-------------|---------------|----------|
| P1 - Critical | Complete service outage | 15 minutes | All instances unhealthy, RDS unavailable |
| P2 - High | Major degradation | 1 hour | 50%+ instances unhealthy, high error rate |
| P3 - Medium | Minor degradation | 4 hours | Single instance failure, elevated latency |
| P4 - Low | No user impact | 24 hours | Cost anomaly, security advisory |

---

## Azure WAF Equivalent

| AWS Tool | Azure Equivalent |
|----------|------------------|
| CloudWatch Dashboards | Azure Monitor Workbooks |
| CloudWatch Alarms | Azure Monitor Alerts |
| AWS Systems Manager | Azure Automation / Run Command |
| AWS Config | Azure Policy |
| GuardDuty | Microsoft Defender for Cloud |
| Security Hub | Microsoft Defender for Cloud (unified view) |
