# Runbook: ASG Instance Recovery

**Severity:** Medium  
**Last Updated:** June 2026  
**Owner:** Dr. Tatianna Gilliam

---

## Overview

This runbook covers EC2 instance failures within the Auto Scaling Group and validates ASG self-healing.

**Recovery Time:** 2-5 minutes (ASG launches replacement)  
**Session Impact:** None (sessions stored in Redis)

---

## Symptoms

- CloudWatch alarm: `erp-multi-tier-prod-unhealthy-hosts`
- ALB target group shows unhealthy targets
- Reduced instance count in ASG
- Application latency spike during instance termination

---

## Diagnosis

### 1. Check ASG Status

```bash
# ASG current state
aws autoscaling describe-auto-scaling-groups \
  --auto-scaling-group-names erp-multi-tier-prod-asg \
  --query 'AutoScalingGroups[0].{
    Desired:DesiredCapacity,
    Running:Instances[?LifecycleState==`InService`]|length(@),
    Min:MinSize,
    Max:MaxSize,
    Health:HealthCheckType
  }'

# Recent scaling activities
aws autoscaling describe-scaling-activities \
  --auto-scaling-group-name erp-multi-tier-prod-asg \
  --max-items 10
```

### 2. Check Target Group Health

```bash
aws elbv2 describe-target-health \
  --target-group-arn <target-group-arn> \
  --query 'TargetHealthDescriptions[*].{
    Target:Target.Id,
    State:TargetHealth.State,
    Reason:TargetHealth.Reason
  }'
```

### 3. Check Instance Status

```bash
# Get instances in ASG
INSTANCE_IDS=$(aws autoscaling describe-auto-scaling-groups \
  --auto-scaling-group-names erp-multi-tier-prod-asg \
  --query 'AutoScalingGroups[0].Instances[*].InstanceId' \
  --output text)

# Check instance status
aws ec2 describe-instance-status \
  --instance-ids $INSTANCE_IDS \
  --query 'InstanceStatuses[*].{
    InstanceId:InstanceId,
    State:InstanceState.Name,
    SystemStatus:SystemStatus.Status,
    InstanceStatus:InstanceStatus.Status
  }'
```

---

## Response Procedures

### Single Instance Failure (ASG Self-Healing)

**Expected Behavior:** ASG automatically launches replacement

1. **Verify ASG is launching replacement:**
   ```bash
   aws autoscaling describe-scaling-activities \
     --auto-scaling-group-name erp-multi-tier-prod-asg \
     --query 'Activities[0].{
       Activity:Description,
       Status:StatusCode,
       Cause:Cause
     }'
   ```

2. **Monitor new instance launch:**
   ```bash
   watch -n 10 "aws autoscaling describe-auto-scaling-groups \
     --auto-scaling-group-names erp-multi-tier-prod-asg \
     --query 'AutoScalingGroups[0].Instances[*].{Id:InstanceId,State:LifecycleState,Health:HealthStatus}'"
   ```

3. **Verify target group health once instance passes health check:**
   ```bash
   aws elbv2 describe-target-health \
     --target-group-arn <target-group-arn>
   ```

### Multiple Instance Failures

**If more than 50% of instances are unhealthy:**

1. **Check for AZ-level issues:**
   ```bash
   # Check instance distribution
   aws autoscaling describe-auto-scaling-groups \
     --auto-scaling-group-names erp-multi-tier-prod-asg \
     --query 'AutoScalingGroups[0].Instances[*].AvailabilityZone' \
     | sort | uniq -c
   ```

2. **Check AWS Health Dashboard** for service disruptions

3. **If AZ issue confirmed, verify ASG is rebalancing:**
   ```bash
   aws autoscaling describe-scaling-activities \
     --auto-scaling-group-name erp-multi-tier-prod-asg \
     --max-items 20
   ```

### ASG Not Launching Replacements

**If ASG is not self-healing:**

1. **Check ASG suspended processes:**
   ```bash
   aws autoscaling describe-auto-scaling-groups \
     --auto-scaling-group-names erp-multi-tier-prod-asg \
     --query 'AutoScalingGroups[0].SuspendedProcesses'
   ```

2. **Resume if suspended:**
   ```bash
   aws autoscaling resume-processes \
     --auto-scaling-group-name erp-multi-tier-prod-asg
   ```

3. **Check launch template validity:**
   ```bash
   aws ec2 describe-launch-template-versions \
     --launch-template-name erp-multi-tier-prod-lt \
     --versions '$Latest'
   ```

4. **Check for EC2 service limits:**
   ```bash
   aws service-quotas get-service-quota \
     --service-code ec2 \
     --quota-code L-1216C47A  # Running On-Demand Standard instances
   ```

---

## Manual Intervention

### Force Instance Refresh

**Use when:** Launch template updated, AMI patched, configuration changed

```bash
aws autoscaling start-instance-refresh \
  --auto-scaling-group-name erp-multi-tier-prod-asg \
  --preferences '{
    "MinHealthyPercentage": 90,
    "InstanceWarmup": 300
  }'

# Monitor refresh status
aws autoscaling describe-instance-refreshes \
  --auto-scaling-group-name erp-multi-tier-prod-asg
```

### Manual Scale Out

**Use when:** Need immediate capacity increase

```bash
# Increase desired capacity
aws autoscaling set-desired-capacity \
  --auto-scaling-group-name erp-multi-tier-prod-asg \
  --desired-capacity 5

# Or update min/max
aws autoscaling update-auto-scaling-group \
  --auto-scaling-group-name erp-multi-tier-prod-asg \
  --min-size 3 \
  --desired-capacity 3
```

---

## Session Continuity Validation

Verify sessions survived instance termination:

```bash
# Check Redis connections
redis-cli -h <redis-endpoint> -a <auth-token> --tls INFO clients

# Sample session keys
redis-cli -h <redis-endpoint> -a <auth-token> --tls KEYS "session:*" | head -5

# Verify session TTLs
redis-cli -h <redis-endpoint> -a <auth-token> --tls TTL "session:<sample-key>"
```

---

## Escalation

| Condition | Escalation |
|-----------|------------|
| ASG not launching after 10 minutes | Check EC2 limits, escalate to AWS Support |
| All instances unhealthy | P1 incident, immediate escalation |
| Repeated instance failures same AZ | Check for underlying infrastructure issue |

---

## Post-Incident

1. **Review CloudWatch logs** on terminated instance (if available)
2. **Check for memory/disk exhaustion** patterns
3. **Review security groups** for any changes
4. **Validate health check configuration** is appropriate

---

## Related Runbooks

- [RDS Failover](rds-failover.md)
- [Scaling Events](scaling-events.md)

---

## Azure Equivalent

| AWS | Azure |
|-----|-------|
| Auto Scaling Group | VM Scale Set (VMSS) |
| `describe-scaling-activities` | VMSS Activity Log |
| Target Group health | Backend Pool health probes |
| Instance Refresh | VMSS Rolling Upgrade |
