# Runbook: RDS Multi-AZ Failover

**Severity:** High  
**Last Updated:** June 2026  
**Owner:** Dr. Tatianna Gilliam

---

## Overview

This runbook covers RDS Multi-AZ failover scenarios, including planned failover testing and unplanned failover response.

**RTO:** < 2 minutes (AWS SLA)  
**RPO:** 0 (synchronous replication)

---

## Symptoms

- Application database connection errors
- CloudWatch alarm: `erp-multi-tier-prod-rds-cpu` or connection alarms
- RDS event notification: "Multi-AZ instance failover"
- Application logs showing PostgreSQL connection refused/timeout

---

## Diagnosis

### 1. Check RDS Status

```bash
# Get RDS instance status
aws rds describe-db-instances \
  --db-instance-identifier erp-multi-tier-prod-db \
  --query 'DBInstances[0].{Status:DBInstanceStatus,AZ:AvailabilityZone,MultiAZ:MultiAZ,SecondaryAZ:SecondaryAvailabilityZone}'

# Check recent RDS events
aws rds describe-events \
  --source-identifier erp-multi-tier-prod-db \
  --source-type db-instance \
  --duration 60
```

### 2. Check Application Connectivity

```bash
# Test database connectivity from bastion/SSM
psql -h <rds-endpoint> -U erpadmin -d erpdb -c "SELECT 1;"

# Check connection count
psql -h <rds-endpoint> -U erpadmin -d erpdb -c \
  "SELECT count(*) FROM pg_stat_activity WHERE state = 'active';"
```

### 3. Check CloudWatch Metrics

- `DatabaseConnections` — spike during failover, drop after
- `CPUUtilization` — may spike during recovery
- `FreeStorageSpace` — verify storage is healthy
- `ReplicaLag` — verify read replica is caught up

---

## Response Procedures

### Planned Failover (Testing)

**When:** Quarterly DR testing, maintenance windows

```bash
# 1. Notify stakeholders
# 2. Verify application has connection retry logic

# 3. Initiate failover
aws rds reboot-db-instance \
  --db-instance-identifier erp-multi-tier-prod-db \
  --force-failover

# 4. Monitor failover progress
watch -n 5 "aws rds describe-db-instances \
  --db-instance-identifier erp-multi-tier-prod-db \
  --query 'DBInstances[0].DBInstanceStatus'"

# 5. Verify application recovery
python tests/integration/smoke_test.py --alb-dns <ALB_DNS>

# 6. Check new primary AZ
aws rds describe-db-instances \
  --db-instance-identifier erp-multi-tier-prod-db \
  --query 'DBInstances[0].AvailabilityZone'
```

### Unplanned Failover (Incident)

**When:** Automatic failover triggered by AWS

#### Immediate Actions (0-5 minutes)

1. **Acknowledge alert** in PagerDuty/SNS
2. **Verify failover completed:**
   ```bash
   aws rds describe-db-instances \
     --db-instance-identifier erp-multi-tier-prod-db \
     --query 'DBInstances[0].DBInstanceStatus'
   # Should return "available"
   ```
3. **Check application health:**
   ```bash
   aws elbv2 describe-target-health \
     --target-group-arn <target-group-arn>
   # Verify targets are healthy
   ```

#### Investigation (5-30 minutes)

4. **Review RDS events:**
   ```bash
   aws rds describe-events \
     --source-identifier erp-multi-tier-prod-db \
     --source-type db-instance \
     --duration 120
   ```

5. **Check AWS Health Dashboard** for AZ-level issues

6. **Review CloudTrail** for any API activity that may have triggered failover

7. **Document timeline** in incident ticket

#### Recovery Validation (30-60 minutes)

8. **Run smoke tests:**
   ```bash
   python tests/integration/smoke_test.py \
     --alb-dns <ALB_DNS> \
     --rds-endpoint <RDS_ENDPOINT>
   ```

9. **Verify read replica status:**
   ```bash
   aws rds describe-db-instances \
     --db-instance-identifier erp-multi-tier-prod-db-replica \
     --query 'DBInstances[0].{Status:DBInstanceStatus,ReplicaLag:StatusInfos}'
   ```

10. **Monitor for 30 minutes** before closing incident

---

## Application Connection Retry Requirements

For automatic recovery, ensure application connection pools have:

```python
# Example: SQLAlchemy configuration
engine = create_engine(
    DATABASE_URL,
    pool_pre_ping=True,           # Test connection before use
    pool_recycle=300,             # Recycle connections every 5 minutes
    connect_args={
        "connect_timeout": 5,
        "options": "-c statement_timeout=300000"
    }
)
```

```java
// Example: HikariCP configuration
HikariConfig config = new HikariConfig();
config.setConnectionTimeout(5000);
config.setValidationTimeout(3000);
config.setMaximumPoolSize(20);
config.setConnectionTestQuery("SELECT 1");
```

---

## Escalation

| Condition | Escalation |
|-----------|------------|
| Failover not completing after 5 minutes | AWS Support ticket (Severity 1) |
| Application not recovering after failover | Cloud Architect + DBA |
| Multiple failovers in 24 hours | AWS Support + Root cause investigation |

---

## Post-Incident

1. **Update incident timeline** with resolution
2. **Document lessons learned**
3. **Create follow-up tickets** for improvements
4. **Review connection retry logic** if application didn't recover automatically
5. **Schedule retrospective** if P1/P2 incident

---

## Related Runbooks

- [ASG Instance Recovery](asg-recovery.md)
- [Redis Failover](redis-failover.md)

---

## Azure Equivalent

| AWS | Azure |
|-----|-------|
| RDS Multi-AZ Failover | Azure SQL Zone-Redundant HA failover |
| `aws rds reboot-db-instance --force-failover` | `Invoke-AzSqlDatabaseFailover` |
| RDS Events | Azure SQL Audit Logs |
