# Keycloak Production Migration Guide

## Overview

This guide walks you through migrating from your existing Keycloak setup to the new production-grade infrastructure on ECS Fargate with RDS Multi-AZ and Application Load Balancer.

## Migration Benefits

### From Legacy to Cloud-Native

| Aspect           | Old Setup              | New Setup                       |
| ---------------- | ---------------------- | ------------------------------- |
| **Availability** | Single instance        | Multi-AZ with auto-failover     |
| **Scaling**      | Manual                 | Automatic (3-6 tasks)           |
| **Maintenance**  | OS patching required   | Managed (ECS Fargate)           |
| **Backups**      | Manual snapshots       | Automated daily (30 days)       |
| **Failover**     | Manual intervention    | Automatic (60-120 sec)          |
| **Monitoring**   | Limited                | CloudWatch + Container Insights |
| **Updates**      | Downtime required      | Zero-downtime rolling updates   |
| **Cost**         | Fixed (always running) | Pay-per-use + auto-scaling      |

## Migration Strategy

### Option A: Blue-Green Migration (Recommended for Production)

Run old and new systems in parallel, switch traffic after validation.

**Timeline**: 2-4 weeks (safer, lower risk)

```
Week 1:
  Day 1-2: Deploy new infrastructure (parallel to existing)
  Day 3-5: Configure Keycloak, import realms
  Day 6-7: User acceptance testing

Week 2-3:
  Day 8-10: Training and final verification
  Day 11: DNS cutover (change CNAME to point to ALB)
  Day 12-14: Monitor, verify, handle issues

Week 4:
  Decommission old instance (keep for 30+ days backup)
```

### Option B: Rapid Migration (For non-critical environments)

Deploy new system and migrate as quickly as possible.

**Timeline**: 1 week (faster but slightly higher risk)

```
Day 1: Deploy new infrastructure
Day 2-3: Export data from old, import to new
Day 4: DNS cutover
Day 5-7: Verification and monitoring
```

## Pre-Migration Checklist

### Infrastructure Prerequisites

- [ ] Review DEPLOYMENT_READY.md configuration checklist
- [ ] Prepare keycloak.tfvars with production values
- [ ] Verify ACM certificate is valid and covers your domain
- [ ] Confirm VPC has subnets in 2+ availability zones
- [ ] Verify NAT Gateway is configured for outbound traffic
- [ ] Test security group settings
- [ ] Reserve Elastic IPs if needed for consistency

### Data Preparation

- [ ] Document current Keycloak version
- [ ] List all configured realms
- [ ] Export all custom realm configurations
- [ ] Backup current database
- [ ] Document all Keycloak clients and scopes
- [ ] Export user federation settings
- [ ] Test backup restoration procedure

### Access & Permissions

- [ ] Verify AWS IAM permissions for deployment
- [ ] Ensure Terraform state bucket accessibility
- [ ] Confirm DynamoDB state locking table exists
- [ ] Test AWS CLI access: `aws sts get-caller-identity`

### Communication & Planning

- [ ] Schedule maintenance window
- [ ] Notify all stakeholders
- [ ] Document rollback procedures
- [ ] Identify support team for cutover
- [ ] Create incident response plan

## Step 1: Deploy New Infrastructure

### 1.1 Initialize Deployment

```bash
cd environments/prod/keycloak

# Create your configuration
cp keycloak.tfvars.example keycloak.tfvars

# Edit with your values (use editor of choice)
vim keycloak.tfvars
# OR
nano keycloak.tfvars
```

**Key values to update:**

```hcl
aws_region              = "us-east-1"          # Your region
vpc_id                  = "vpc-xxxxx"          # Your VPC
availability_zones      = ["us-east-1a", "us-east-1b"]
keycloak_hostname       = "keycloak.yourdomain.com"
keycloak_admin_password = "StrongPassword123!"
db_password             = "DBPassword123!"
acm_certificate_arn     = "arn:aws:acm:..."    # Your certificate
db_instance_class       = "db.t3.small"        # Adjust for load
db_allocated_storage    = 100                  # Adjust for data size
```

### 1.2 Initialize and Plan

```bash
# Initialize Terraform
terraform init -backend-config=backend.tfvars

# Review what will be created
terraform plan -var-file=keycloak.tfvars

# Save plan for review
terraform plan -var-file=keycloak.tfvars -out=tfplan
```

**Review the plan output for:**

- ✅ Correct number and type of resources
- ✅ Correct security group rules
- ✅ Multi-AZ RDS configuration
- ✅ Correct instance types and sizes
- ✅ ACM certificate ARN

### 1.3 Deploy

```bash
# Apply the configuration (this takes 10-15 minutes)
terraform apply -var-file=keycloak.tfvars

# Or apply the saved plan
terraform apply tfplan

# Get the outputs
terraform output
```

**Note**: RDS creation is the longest step (3-4 minutes). This is normal.

### 1.4 Verify Deployment

```bash
# Check ECS service is running
aws ecs describe-services \
  --cluster prod-keycloak-cluster \
  --services prod-keycloak-service \
  --query 'services[0].[status,runningCount,desiredCount]'
# Expected: ACTIVE, 3, 3

# Check ECS tasks health
aws ecs list-tasks --cluster prod-keycloak-cluster
aws ecs describe-tasks \
  --cluster prod-keycloak-cluster \
  --tasks <task-arn> \
  --query 'tasks[0].[taskArn,lastStatus]'
# Expected: lastStatus = RUNNING

# Check ALB target health
terraform output -raw alb_target_group_arn
aws elbv2 describe-target-health \
  --target-group-arn <arn-from-output>
# Expected: TargetHealth.State = healthy

# Get the Keycloak URL
terraform output keycloak_url
```

## Step 2: Configure Keycloak

### 2.1 Access Admin Console

```bash
# Get the URL
KEYCLOAK_URL=$(terraform output -raw keycloak_url)

# Access admin console
# URL: $KEYCLOAK_URL/admin
# Username: admin (or your keycloak_admin_user)
# Password: your keycloak_admin_password
```

### 2.2 Initial Setup

1. Access the admin console
2. Complete any required first-time setup
3. Create your master realm admin user if needed
4. Test basic functionality (login, user creation)

## Step 3: Data Migration

### 3.1 Export from Old System

**Option A: Realm Configuration Export (Recommended)**

```bash
# SSH to old Keycloak instance
ssh ec2-user@<old-instance-ip>

# Export all realms
keycloak-migration.sh export-realms /tmp/realms-backup.json

# Or manually via admin console:
# 1. Select realm
# 2. Manage > Export > Export all
# 3. Save JSON file locally
```

**Option B: Database Dump**

```bash
# If using PostgreSQL on old instance
pg_dump -U keycloak_admin keycloak > keycloak-backup.sql

# Transfer to local machine
scp ec2-user@<old-ip>:keycloak-backup.sql .
```

### 3.2 Import to New System

**Option A: Realm Import**

```bash
# Access new Keycloak admin console
# URL: $(terraform output keycloak_url)/admin

# 1. Go to Manage > Import
# 2. Select realm configuration JSON file
# 3. Select "Import" to load configuration
# 4. Verify realm was imported successfully

# Test importing a test realm first before production realms
```

**Option B: Via API**

```bash
# Get admin token
TOKEN=$(curl -X POST https://<keycloak-url>/auth/realms/master/protocol/openid-connect/token \
  -d "username=admin&password=<password>&grant_type=password&client_id=admin-cli" \
  | jq -r '.access_token')

# Import realm
curl -X POST https://<keycloak-url>/admin/realms \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d @realms-backup.json
```

### 3.3 Verify Migrated Data

```bash
# Check realms
curl -s https://<keycloak-url>/admin/realms \
  -H "Authorization: Bearer $TOKEN" | jq '.[] | .realm'

# Test user login
# 1. Access application login page
# 2. Attempt user authentication
# 3. Verify roles and permissions work

# Check custom configurations
# 1. Verify client configurations match
# 2. Check user federation settings
# 3. Validate custom protocol mappers
```

## Step 4: DNS Cutover

### 4.1 Pre-Cutover Verification

```bash
# Get ALB DNS name
ALB_DNS=$(terraform output -raw alb_dns_name)
echo $ALB_DNS

# Test ALB endpoint directly
curl -I https://$ALB_DNS/health/ready

# Test with old Keycloak still running (parallel test)
# Update /etc/hosts locally to test:
# <alb-ip> keycloak.yourdomain.com

# Run full UAT with ALB endpoint
```

### 4.2 Update DNS

**Option A: Route53 (AWS)**

```bash
# Get the ALB Zone ID
ALB_ZONE_ID=$(terraform output -raw alb_zone_id)

# Update CNAME or A record in Route53
# 1. Go to Route53 console
# 2. Select your hosted zone
# 3. Update record for keycloak.yourdomain.com
# 4. Set target to: <ALB DNS name>
# 5. Set Alias Zone ID to: $ALB_ZONE_ID

# Or via AWS CLI:
aws route53 change-resource-record-sets \
  --hosted-zone-id <ZONE_ID> \
  --change-batch file://dns-change.json
```

**Option B: External DNS Provider (GoDaddy, Namecheap, etc.)**

```
1. Log into DNS provider console
2. Find keycloak.yourdomain.com CNAME or A record
3. Update to point to: <ALB DNS name>
   OR
4. Update A record with ALB Elastic IP (if needed)
5. Wait for TTL to expire (usually 5 minutes to 1 hour)
6. Test from multiple locations
```

### 4.3 Monitor Cutover

```bash
# Watch logs in real-time
aws logs tail /ecs/prod-keycloak --follow

# Monitor ALB health
watch 'aws elbv2 describe-target-health \
  --target-group-arn <arn> \
  --query "TargetHealthDescriptions[].TargetHealth.State" \
  --output text'

# Monitor ECS service
watch 'aws ecs describe-services \
  --cluster prod-keycloak-cluster \
  --services prod-keycloak-service \
  --query "services[0].[runningCount,desiredCount]"'

# Monitor error rates
# Check CloudWatch alarms
# Monitor application logs from client side
```

## Step 5: Post-Migration Verification

### 5.1 Functional Testing

- [ ] Access admin console via HTTPS
- [ ] Verify all realms are present
- [ ] Verify all users can login
- [ ] Verify all clients are configured
- [ ] Verify custom protocol mappers work
- [ ] Verify user federation (if used)
- [ ] Verify SSO flows
- [ ] Verify API access

### 5.2 Performance Testing

```bash
# Monitor CloudWatch metrics
aws cloudwatch get-metric-statistics \
  --namespace AWS/ECS \
  --metric-name CPUUtilization \
  --dimensions Name=ClusterName,Value=prod-keycloak-cluster \
  --start-time 2024-01-01T00:00:00Z \
  --end-time 2024-01-01T01:00:00Z \
  --period 300 \
  --statistics Average

# Check RDS metrics
aws cloudwatch get-metric-statistics \
  --namespace AWS/RDS \
  --metric-name CPUUtilization \
  --dimensions Name=DBInstanceIdentifier,Value=prod-keycloak-db \
  --start-time 2024-01-01T00:00:00Z \
  --end-time 2024-01-01T01:00:00Z \
  --period 300 \
  --statistics Average,Maximum
```

### 5.3 Load Testing (Optional but Recommended)

```bash
# Use Apache JMeter, Gatling, or similar
# Test typical user load (e.g., 100 concurrent users)
# Monitor resource usage during load test
# Verify auto-scaling triggers (if load > threshold)
# Verify system returns to baseline after load
```

## Step 6: Decommission Old System

### 6.1 Verification Timeframe

**Before decommissioning, wait:**

- Minimum 7 days of stable operation
- Monitor for any issues or user complaints
- Verify no critical issues in CloudWatch logs
- Get sign-off from stakeholders

### 6.2 Backup Old System

```bash
# Create final snapshot of old database
aws rds create-db-snapshot \
  --db-instance-identifier <old-db-id> \
  --db-snapshot-identifier old-keycloak-final-backup

# Wait for snapshot to complete
aws rds describe-db-snapshots \
  --db-snapshot-identifier old-keycloak-final-backup \
  --query 'DBSnapshots[0].Status'
```

### 6.3 Terminate Old Resources

```bash
# Stop old EC2 instance (don't terminate yet)
aws ec2 stop-instances --instance-ids <old-instance-id>

# Keep running for 30 days as backup, then:
aws ec2 terminate-instances --instance-ids <old-instance-id>

# Delete old database (creates final snapshot automatically)
# Via AWS Console or CLI
aws rds delete-db-instance \
  --db-instance-identifier <old-db-id> \
  --skip-final-snapshot  # Be careful with this!
```

## Rollback Procedure

If critical issues arise after cutover:

### 6.1 DNS Rollback (Fastest)

```bash
# Revert DNS to point to old system
aws route53 change-resource-record-sets \
  --hosted-zone-id <ZONE_ID> \
  --change-batch '{
    "Changes": [{
      "Action": "UPSERT",
      "ResourceRecordSet": {
        "Name": "keycloak.yourdomain.com",
        "Type": "CNAME",
        "TTL": 300,
        "ResourceRecords": [{"Value": "old-keycloak.example.com"}]
      }
    }]
  }'

# Wait for DNS propagation (5 minutes to 1 hour)
# Verify traffic returns to old system
```

### 6.2 Database Rollback

If data corruption occurred in new system:

```bash
# Check new RDS backup
aws rds describe-db-snapshots \
  --db-instance-identifier prod-keycloak-db

# Restore from backup (creates new instance)
aws rds restore-db-instance-from-db-snapshot \
  --db-instance-identifier prod-keycloak-db-restored \
  --db-snapshot-identifier <snapshot-id>

# Update ECS task definition with new RDS endpoint
# Redeploy ECS service
```

## Troubleshooting Migration Issues

### Issue: Tasks not becoming healthy

```bash
# Check logs
aws logs tail /ecs/prod-keycloak --follow

# Common causes:
# 1. Database not reachable - verify security groups
# 2. Health check endpoint failing - check application logs
# 3. Invalid environment variables - review task definition
# 4. Insufficient resources - increase task CPU/memory

# Restart tasks to trigger new deployment
aws ecs update-service \
  --cluster prod-keycloak-cluster \
  --service prod-keycloak-service \
  --force-new-deployment
```

### Issue: Database connection failures

```bash
# Verify RDS is running
aws rds describe-db-instances \
  --db-instance-identifier prod-keycloak-db \
  --query 'DBInstances[0].DBInstanceStatus'

# Check security group rules
aws ec2 describe-security-groups \
  --group-ids <rds-sg-id>

# Verify ECS can reach RDS
# SSH into ECS task and test connection
# (Requires ECS Exec enabled)
```

### Issue: Data import failed

```bash
# Check ECS logs for import errors
aws logs filter-log-events \
  --log-group-name /ecs/prod-keycloak \
  --filter-pattern "ERROR"

# Retry import from backup
# Manually restore RDS from snapshot if needed
aws rds restore-db-instance-from-db-snapshot \
  --db-instance-identifier prod-keycloak-db-restore-test \
  --db-snapshot-identifier <backup-snapshot>
```

## Post-Cutover Monitoring

### Daily Checks

```bash
# Check ECS service health
aws ecs describe-services \
  --cluster prod-keycloak-cluster \
  --services prod-keycloak-service

# Monitor CloudWatch logs
aws logs tail /ecs/prod-keycloak --follow --since 1h

# Check RDS status
aws rds describe-db-instances \
  --db-instance-identifier prod-keycloak-db
```

### Weekly Reviews

- [ ] Review CloudWatch logs for errors
- [ ] Check CPU and memory utilization trends
- [ ] Verify backup snapshots were created
- [ ] Review auto-scaling events
- [ ] Check database query performance
- [ ] Verify all user logins working
- [ ] Confirm no customer complaints

### Monthly Maintenance

- [ ] Test RDS snapshot restore procedure
- [ ] Update Keycloak version (if needed)
- [ ] Review and optimize resource sizing
- [ ] Check cost trends
- [ ] Update documentation
- [ ] Review security configurations

## FAQ

**Q: How long does the migration take?**  
A: Deployment: 15-20 minutes. Data import: 5-30 minutes depending on realm size. DNS propagation: 5 minutes to 1 hour. Total: Plan for 2-4 hours maintenance window.

**Q: What if DNS doesn't propagate quickly?**  
A: Lower TTL before cutover (set to 60 or 300 seconds). After cutover, you can increase it back to 3600+ seconds.

**Q: How do I test without affecting users?**  
A: Use local /etc/hosts file modification to test ALB before DNS cutover. This allows full UAT without impacting users.

**Q: Can I keep the old system running during migration?**  
A: Yes! Blue-green migration allows both systems to run in parallel. Use test endpoints to validate before cutover.

**Q: What if I need to rollback?**  
A: DNS rollback takes 5-60 minutes (propagation time). Have your old system ready to accept traffic immediately if needed.

**Q: How often should I test backups?**  
A: Monthly minimum. Include restore testing in your disaster recovery drills.

## Success Criteria

Your migration is successful when:

- ✅ All ECS tasks are healthy and running
- ✅ All realms and users are accessible
- ✅ User authentication works end-to-end
- ✅ No errors in CloudWatch logs (after initial startup)
- ✅ CPU and memory utilization are reasonable
- ✅ Database backups are automatic
- ✅ All stakeholders confirm functionality
- ✅ Monitoring and alerts are configured

---

**Support**: Refer to README.md for troubleshooting details and additional resources.
