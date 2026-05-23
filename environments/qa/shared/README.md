# QA Shared Infrastructure

This Terraform configuration manages shared infrastructure resources for the QA environment.

## Resources Managed

- **IAM Role**: ECS Task Execution Role with necessary permissions
- **S3 Buckets**:
  - `qhs-xfer-qa` - Transfer bucket for QA environment
  - `qualexaqafiles` - General QA files storage
- **Secrets Manager**:
  - SMTP configuration for Office 365
  - SFTP configuration for Nations Benefits
  - Connecture CMS API keys
- **Lambda Function**: Automated daily RDS sync from production to QA
- **EventBridge Rule**: Scheduled trigger for daily RDS sync

## RDS Daily Sync Automation

This infrastructure includes an automated Lambda function that copies the production CoreAPI RDS database to QA daily.

### How It Works

The automated RDS sync process:

1. **Creates a snapshot** of the production RDS instance (`coreapidb-prod` in `us-east-1`)
2. **Waits for completion** of the production snapshot
3. **Copies the snapshot** from `us-east-1` to `us-west-1` (QA region)
4. **Waits for the copy** to complete in QA region
5. **Stops the QA RDS instance** (required before restore)
6. **Restores from snapshot** to the QA RDS instance (`qualexa-coreapi-qa-db`)
7. **Cleans up old snapshots** (keeps last 7 days)

### Schedule

- **Default**: 2:00 AM UTC daily
- **Customizable**: Via `rds_sync_schedule` variable using cron format

### Important Notes

- ⚠️ **Data Loss**: The QA database is completely replaced during the sync. Any changes made in QA will be lost.
- ⏱️ **Downtime**: QA database will be unavailable for approximately 15-30 minutes during the sync.
- 🔐 **Credentials**: No RDS credentials are stored or used in the Lambda function - it uses AWS SDK with IAM permissions.
- 📊 **Snapshots**: Snapshots are automatically cleaned up after 7 days to control costs.

### Enabling/Disabling

To disable daily sync:

```hcl
enable_rds_daily_sync = false
```

To change the schedule:

```hcl
rds_sync_schedule = "cron(0 3 * * ? *)"  # 3 AM UTC instead of 2 AM
```

### Monitoring

View Lambda function logs in CloudWatch:

```bash
aws logs tail /aws/lambda/rds-daily-sync-coreapi-qa --follow
```

Check the RDS instance status:

```bash
aws rds describe-db-instances \
  --db-instance-identifier qualexa-coreapi-qa-db \
  --region us-west-1
```

### Manual Trigger

Manually trigger the sync using AWS Lambda console or CLI:

```bash
aws lambda invoke \
  --function-name rds-daily-sync-coreapi-qa \
  --region us-west-1 \
  response.json

cat response.json
```

### Troubleshooting

**Lambda fails with "No valid credential sources"**

- Ensure the IAM role has RDS permissions in both regions

**Snapshot copy fails**

- Verify KMS keys are accessible across regions if using encryption
- Check IAM permissions for cross-region operations

**Restore fails**

- Ensure QA RDS instance is stopped before restore
- Check that QA instance has enough storage for the restored snapshot

**Old snapshots not cleaning up**

- Lambda may lack permissions to delete snapshots
- Check IAM role permissions

## Prerequisites

1. AWS CLI configured with appropriate credentials
2. Terraform >= 1.0
3. Access to the S3 backend bucket for state storage

## Usage

1. Copy the example tfvars file:

   ```bash
   cp shared.tfvars.example shared.tfvars
   ```

2. Edit `shared.tfvars` with your actual values (especially secrets)

3. Initialize Terraform:

   ```bash
   cd environments/qa/shared
   ../../../terraform.sh init
   ```

4. Plan the changes:

   ```bash
   ../../../terraform.sh plan -var-file=shared.tfvars
   ```

5. Apply the changes:

   ```bash
   ../../../terraform.sh apply -var-file=shared.tfvars
   ```

## State Management

State is stored in S3 at:

- Bucket: `terraform-state-bucket-dev1925`
- Key: `qa/shared/terraform.tfstate`
- Region: `us-east-2`

## Notes

- The ECS Task Execution Role is shared across all QA applications
- S3 buckets have server-side encryption enabled by default
- Secrets should be rotated regularly according to security policies
