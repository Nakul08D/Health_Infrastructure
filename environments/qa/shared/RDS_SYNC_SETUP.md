# RDS Daily Sync Automation - Implementation Guide

## Overview

I've implemented an automated daily backup system that copies your production CoreAPI RDS database to QA. This ensures QA always has fresh production data for testing while maintaining data isolation.

## What Was Created

### 1. **Lambda Function** (`rds_sync_lambda.py`)

- **Location**: `environments/qa/shared/rds_sync_lambda.py`
- **Function**: Orchestrates the entire sync process
- **Triggered**: Daily at 2:00 AM UTC (configurable)

### 2. **Terraform Infrastructure** (in `environments/qa/shared/`)

#### Added to `main.tf`

- **IAM Role**: `rds_sync_lambda_role` - Allows Lambda to manage RDS snapshots
- **IAM Policy**: Fine-grained permissions for snapshot operations
- **Lambda Function**: `rds_daily_sync` - Executes the sync
- **EventBridge Rule**: `rds_daily_sync_schedule` - Triggers Lambda on schedule
- **Lambda Permission**: Allows EventBridge to invoke Lambda

#### Updated `variables.tf`

- `enable_rds_daily_sync` - Enable/disable the feature (default: true)
- `rds_sync_schedule` - Cron schedule in UTC (default: 2 AM daily)
- `prod_rds_identifier` - Production RDS name (coreapidb-prod)
- `prod_rds_region` - Production region (us-east-1)
- `qa_rds_identifier` - QA RDS name (qualexa-coreapi-qa-db)
- `qa_rds_region` - QA region (us-west-1)

#### Updated `outputs.tf`

- Lambda function name and ARN
- EventBridge rule name and ARN
- RDS identifiers and sync status

#### Updated `providers.tf`

- Added `archive` provider for Lambda code packaging

### 3. **Configuration Files**

#### `shared.tfvars.example` and `shared-qa.tfvars`

- New section for RDS sync configuration
- Default values set to your production/QA identifiers

## How It Works

The daily sync process (executed every day at 2 AM UTC):

```
1. Create snapshot of production RDS (coreapidb-prod, us-east-1)
2. Wait for snapshot to complete
3. Copy snapshot from us-east-1 to us-west-1 (cross-region)
4. Wait for copy to complete in us-west-1
5. Stop the QA RDS instance (required for restore)
6. Delete the existing QA RDS instance
7. Restore QA RDS from the snapshot
8. Wait for restore to complete (usually 10-30 minutes)
9. Clean up old snapshots (keep only last 7 days)
```

**Total time**: Usually 15-30 minutes depending on database size.

## Deployment Steps

### 1. Review the Changes

All changes are in the `environments/qa/shared/` directory:

- New file: `rds_sync_lambda.py`
- Modified: `main.tf`, `variables.tf`, `outputs.tf`, `providers.tf`
- Updated: `shared.tfvars.example`, `shared-qa.tfvars`, `README.md`

### 2. Deploy the Infrastructure

```bash
cd environments/qa/shared

# Initialize Terraform (first time only)
../../../terraform.sh init

# Review the changes
../../../terraform.sh plan -var-file=shared-qa.tfvars

# Apply the changes
../../../terraform.sh apply -var-file=shared-qa.tfvars
```

### 3. Verify Deployment

```bash
# Check outputs
../../../terraform.sh output

# Get the Lambda function name
LAMBDA_NAME=$(../../../terraform.sh output -raw rds_sync_lambda_function_name)
echo "Lambda function: $LAMBDA_NAME"

# Check EventBridge rule
aws events describe-rule \
  --name rds-daily-sync-coreapi-qa \
  --region us-west-1
```

## Configuration Options

### Change the Sync Schedule

Edit `shared-qa.tfvars`:

```hcl
# Sync at 3 AM UTC instead of 2 AM
rds_sync_schedule = "cron(0 3 * * ? *)"

# Sync at 1 PM UTC (13:00)
rds_sync_schedule = "cron(0 13 * * ? *)"
```

### Disable the Sync

```hcl
enable_rds_daily_sync = false
```

### Cron Format

The `rds_sync_schedule` uses AWS EventBridge cron format:

```
cron(minute hour day month ? day-of-week)

Examples:
cron(0 2 * * ? *)    # 2 AM UTC every day
cron(0 22 ? * FRI *)  # 10 PM UTC every Friday
cron(30 14 15 * ? *) # 2:30 PM UTC on the 15th of each month
```

## Monitoring

### View Logs

```bash
# Watch real-time logs
aws logs tail /aws/lambda/rds-daily-sync-coreapi-qa --follow --region us-west-1

# Get last 50 log entries
aws logs tail /aws/lambda/rds-daily-sync-coreapi-qa --max-items 50 --region us-west-1
```

### Check RDS Instance Status

```bash
aws rds describe-db-instances \
  --db-instance-identifier qualexa-coreapi-qa-db \
  --region us-west-1 \
  --query 'DBInstances[0].[DBInstanceStatus,DBInstanceIdentifier,Engine]' \
  --output text
```

### Manual Trigger

Test the Lambda function manually:

```bash
aws lambda invoke \
  --function-name rds-daily-sync-coreapi-qa \
  --region us-west-1 \
  response.json

# View the result
cat response.json | jq .
```

## Important Notes

### ⚠️ Data Loss Warning

- **The QA database is completely replaced during the sync**
- Any changes made in QA will be lost after the sync completes
- All data is replaced with the latest production snapshot

### ⏱️ Downtime

- QA database will be unavailable for 15-30 minutes during the sync
- Plan QA testing accordingly (don't schedule critical QA tests during sync window)

### 🔐 Security

- No RDS passwords are stored in the Lambda function
- Uses AWS IAM roles for authentication (more secure than credentials)
- Snapshots are encrypted (uses RDS default encryption)
- Old snapshots are automatically cleaned up to reduce costs

### 💰 Cost Implications

- **Snapshots**: ~$0.05 per GB-month (temporary during copy)
- **Data transfer**: Free (cross-region copy is free within AWS)
- **Lambda**: Negligible (short execution, minimal memory)
- **Estimated monthly cost**: $5-15 depending on database size

## Troubleshooting

### Lambda Fails with "Access Denied"

The IAM role may lack permissions. Check the role:

```bash
aws iam get-role-policy \
  --role-name rds-sync-lambda-role-qa \
  --policy-name rds-sync-lambda-policy-qa \
  --region us-west-1
```

### Snapshot Copy Fails

Verify cross-region access:

```bash
# List snapshots in prod region
aws rds describe-db-snapshots \
  --region us-east-1 \
  --query 'DBSnapshots[?contains(DBSnapshotIdentifier, `rds-sync`)]'

# List snapshots in QA region
aws rds describe-db-snapshots \
  --region us-west-1 \
  --query 'DBSnapshots[?contains(DBSnapshotIdentifier, `rds-sync`)]'
```

### Restore Fails

Check that the QA instance was deleted and the snapshot is available:

```bash
# Verify QA instance status
aws rds describe-db-instances \
  --db-instance-identifier qualexa-coreapi-qa-db \
  --region us-west-1 \
  2>&1

# If it exists but stuck, you can check the status
```

### Old Snapshots Not Cleaning Up

The Lambda may lack delete permissions. Manually clean up:

```bash
# List old snapshots (older than 7 days)
aws rds describe-db-snapshots \
  --region us-west-1 \
  --query 'DBSnapshots[?contains(DBSnapshotIdentifier, `rds-sync`)]'

# Delete a specific snapshot
aws rds delete-db-snapshot \
  --db-snapshot-identifier <snapshot-name> \
  --region us-west-1
```

## Files Modified

```
environments/qa/shared/
├── main.tf                    # Added Lambda, IAM, EventBridge
├── variables.tf               # Added RDS sync variables
├── outputs.tf                 # Added Lambda/EventBridge outputs
├── providers.tf               # Added archive provider
├── shared.tfvars.example      # Added RDS sync config examples
├── shared-qa.tfvars           # Added RDS sync config values
├── README.md                  # Added RDS sync documentation
└── rds_sync_lambda.py         # NEW: Lambda function code
```

## Next Steps

1. **Deploy**: Run the Terraform apply command above
2. **Monitor**: Check the first sync at 2 AM UTC (or manually trigger)
3. **Verify**: Confirm QA database has production data
4. **Schedule**: Consider if the sync time works with your QA schedule
5. **Test**: Run application tests against the synced data

## Support

For issues or questions:

1. Check logs in CloudWatch: `/aws/lambda/rds-daily-sync-coreapi-qa`
2. Review Lambda function output from manual invocation
3. Verify IAM permissions on the Lambda role
4. Check RDS instance status in AWS Console

---

**Created**: January 16, 2026  
**Feature**: Automated daily RDS sync (Prod → QA)  
**Status**: Ready for deployment
