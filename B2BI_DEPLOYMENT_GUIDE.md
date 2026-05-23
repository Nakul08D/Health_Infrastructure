# B2BI Reveleer Deployment Guide

Complete guide for deploying AWS B2B Data Interchange (B2BI) for Reveleer 837P claims processing across all environments.

## Overview

This deployment uses a hybrid approach:

- **CloudFormation**: Manages B2BI resources (Profile, Transformer, Capability, Partnership)
- **Terraform**: Deploys CloudFormation stack and manages S3 bucket policies
- **Existing Infrastructure**: Uses S3 buckets managed by Terraform in `shared` components

## Prerequisites

1. **Terraform installed**: Version >= 1.0
2. **AWS CLI configured**: With SSO or credentials
3. **Shared infrastructure deployed**: All environments must have `shared` component deployed first
4. **AWS B2B Data Interchange service available**: In your region (us-east-2 for dev/prod, us-west-1 for QA)

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                    Terraform Wrapper                        │
│  ┌────────────────────────────────────────────────────┐    │
│  │         CloudFormation Stack                       │    │
│  │  ┌──────────────┐  ┌────────────────┐             │    │
│  │  │  B2BI        │  │  B2BI          │             │    │
│  │  │  Profile     │──│  Transformer   │             │    │
│  │  └──────────────┘  └────────────────┘             │    │
│  │         │                  │                       │    │
│  │  ┌──────▼──────┐    ┌─────▼────────┐             │    │
│  │  │  B2BI       │    │  B2BI        │             │    │
│  │  │  Capability │────│  Partnership │             │    │
│  │  └─────────────┘    └──────────────┘             │    │
│  └────────────────────────────────────────────────────┘    │
└─────────────────────────────────────────────────────────────┘
                         │
                         ▼
              ┌──────────────────────┐
              │  Existing S3 Bucket  │
              │  (Terraform Managed) │
              │  - qhs-xfer          │
              │  - qhs-xfer-qa       │
              │  - qhs-xfer-prod     │
              └──────────────────────┘
```

## Deployment Order

### Phase 1: Update Shared Components (S3 Bucket Policies)

Deploy updated bucket policies to allow B2BI service access.

#### 1.1 Dev Environment

```bash
cd environments/dev/shared
source ../../../helpers/load-aws-creds.sh

# Review changes
terraform plan -var-file=shared-dev.tfvars

# Apply (adds B2BI bucket policies)
terraform apply -var-file=shared-dev.tfvars
```

#### 1.2 QA Environment

```bash
cd environments/qa/shared
source ../../../helpers/load-aws-creds.sh

# Review changes
terraform plan -var-file=shared.tfvars

# Apply (adds B2BI bucket policies)
terraform apply -var-file=shared.tfvars
```

#### 1.3 Production Environment

```bash
cd environments/prod/shared
source ../../../helpers/load-aws-creds.sh

# Review changes
terraform plan -var-file=shared.tfvars

# Apply (adds B2BI bucket policies)
terraform apply -var-file=shared.tfvars
```

### Phase 2: Deploy B2BI Components

Deploy B2BI resources via CloudFormation wrapped in Terraform.

#### 2.1 Dev Environment

```bash
cd environments/dev/b2bi-reveleer

# Copy and configure
cp b2bi-reveleer.tfvars.example b2bi-reveleer.tfvars
vim b2bi-reveleer.tfvars  # Review settings

# Initialize
terraform init

# Plan
terraform plan -var-file=b2bi-reveleer.tfvars

# Apply
terraform apply -var-file=b2bi-reveleer.tfvars
```

**Expected Duration**: 5-10 minutes

#### 2.2 QA Environment

```bash
cd environments/qa/b2bi-reveleer

# Copy and configure
cp b2bi-reveleer.tfvars.example b2bi-reveleer.tfvars
vim b2bi-reveleer.tfvars  # Review settings

# Initialize
terraform init

# Plan
terraform plan -var-file=b2bi-reveleer.tfvars

# Apply
terraform apply -var-file=b2bi-reveleer.tfvars
```

**Expected Duration**: 5-10 minutes

#### 2.3 Production Environment ⚠️

**CRITICAL**: Deploy to production only after successful testing in Dev and QA.

```bash
cd environments/prod/b2bi-reveleer

# Copy and configure
cp b2bi-reveleer.tfvars.example b2bi-reveleer.tfvars
vim b2bi-reveleer.tfvars  # VERIFY all settings

# Confirm production settings:
# - usage_indicator_code = "P"
# - starting_interchange_control_number = 100000001
# - profile_email = production email

# Initialize
terraform init

# Plan and review carefully
terraform plan -var-file=b2bi-reveleer.tfvars

# Apply
terraform apply -var-file=b2bi-reveleer.tfvars
```

**Expected Duration**: 5-10 minutes

## Verification

### 1. Check CloudFormation Stack

```bash
# Dev
aws cloudformation describe-stacks \
  --stack-name reveleer-837p-b2bi-dev \
  --region us-east-2 \
  --query 'Stacks[0].StackStatus'

# QA
aws cloudformation describe-stacks \
  --stack-name reveleer-837p-b2bi-qa \
  --region us-west-1 \
  --query 'Stacks[0].StackStatus'

# Prod
aws cloudformation describe-stacks \
  --stack-name reveleer-837p-b2bi-prod \
  --region us-east-2 \
  --query 'Stacks[0].StackStatus'
```

Expected output: `"CREATE_COMPLETE"`

### 2. Check B2BI Resources

```bash
# List profiles
aws b2bi list-profiles --region us-east-2

# List transformers
aws b2bi list-transformers --region us-east-2

# List capabilities
aws b2bi list-capabilities --region us-east-2

# List partnerships
aws b2bi list-partnerships --region us-east-2
```

### 3. Check S3 Bucket Folders

```bash
# Dev
aws s3 ls s3://qhs-xfer/reveleer/outbound/837P/

# QA
aws s3 ls s3://qhs-xfer-qa/reveleer/outbound/837P/ --region us-west-1

# Prod
aws s3 ls s3://qhs-xfer-prod/reveleer/outbound/837P/
```

Folders should exist: `input/`, `output/`, `failed/`

### 4. Test Upload (Dev Only)

```bash
# Create a test file
echo "TEST" > test-claim.txt

# Upload to dev input folder
aws s3 cp test-claim.txt s3://qhs-xfer/reveleer/outbound/837P/input/

# Check for processing (B2BI will attempt to validate)
aws s3 ls s3://qhs-xfer/reveleer/outbound/837P/failed/

# Clean up
aws s3 rm s3://qhs-xfer/reveleer/outbound/837P/input/test-claim.txt
aws s3 rm s3://qhs-xfer/reveleer/outbound/837P/failed/test-claim.txt
```

## Configuration Summary

### Environment-Specific Settings

| Setting         | Dev                        | QA                            | Prod                       |
| --------------- | -------------------------- | ----------------------------- | -------------------------- |
| Region          | us-east-2                  | us-west-1                     | us-east-2                  |
| S3 Bucket       | qhs-xfer                   | qhs-xfer-qa                   | qhs-xfer-prod              |
| Usage Indicator | T (Test)                   | T (Test)                      | P (Production)             |
| Starting ISA13  | 1                          | 10001                         | 100000001                  |
| Profile Email   | edi@healthymississippi.com | edi-qa@healthymississippi.com | edi@healthymississippi.com |

### Common Settings (All Environments)

| Setting              | Value                                 |
| -------------------- | ------------------------------------- |
| Reveleer Receiver ID | 80882                                 |
| Payer Name           | EDSCMS                                |
| Claim Filing         | MB                                    |
| EDI Version          | 005010X222A1                          |
| Delimiters           | : (Component), \* (Data), ~ (Segment) |

## Monitoring

### CloudWatch Logs

B2BI logs are automatically created at:

- Log group: `/aws/b2bi/<profile-id>`
- Check after first file upload

### CloudWatch Alarms (Recommended)

Create alarms for:
rms (Recommended)

Create alarms for:

```bash
# Example: Failed transformation count
aws cloudwatch put-metric-alarm \
  --alarm-name b2bi-reveleer-failures-prod \
  --alarm-description "Alert on failed B2BI transformations" \
  --metric-name TransformationErrors \
  --namespace AWS/B2BI \
  --statistic Sum \
  --period 300 \
  --threshold 1 \
  --comparison-operator GreaterThanThreshold \
  --evaluation-periods 1
```

## Troubleshooting

### CloudFormation Stack Fails

```bash
# Get error details
aws cloudformation describe-stack-events \
  --stack-name reveleer-837p-b2bi-dev \
  --region us-east-2 \
  --max-items 20
```

### S3 Access Denied

1. Verify shared component deployed successfully
2. Check bucket policy includes B2BI statements
3. Verify bucket name matches in CloudFormation parameters

### Transformer Validation Errors

1. Check CloudWatch Logs for detailed error messages
2. Verify EDI file format (X12 837P)
3. Confirm Reveleer-specific fields (Receiver ID, Payer Name)
4. Review JSONATA transformer rules in CloudFormation template

## Rollback

### Rollback B2BI Component

```bash
cd environments/{env}/b2bi-reveleer

# Destroy CloudFormation stack
terraform destroy -var-file=b2bi-reveleer.tfvars
```

**Warning**: This deletes all B2BI resources (Profile, Transformer, Capability, Partnership). Control numbers will reset on redeployment.

### Rollback S3 Bucket Policies

If B2BI policies cause issues:

1. Comment out B2BI statements in `environments/{env}/shared/main.tf`
2. Re-apply: `terraform apply -var-file=shared.tfvars`

## Migration Path

When Terraform adds native B2BI support (issue [#40988](https://github.com/hashicorp/terraform-provider-aws/issues/40988)):

1. Export CloudFormation outputs
2. Create native Terraform resources
3. Import existing B2BI resources to Terraform state
4. Delete CloudFormation stack
5. Update Terraform configuration

## Support

### Contacts

- **AWS Support**: Premium support case
- **Reveleer Technical**: <edi@reveleer.com>
- **Internal Team**: <edi@healthymississippi.com>

### Useful Links

- [AWS B2BI Documentation](https://docs.aws.amazon.com/b2bi/)
- [HIPAA 5010 837P TR3](https://www.cms.gov/medicare/regulations-guidance/administrative-simplification/hipaa-version-5010)
- [Terraform AWS Provider Issue #40988](https://github.com/hashicorp/terraform-provider-aws/issues/40988)

## Post-Deployment Tasks

1. **Test with sample file**: Upload valid 837P EDI file to dev input folder
2. **Verify output**: Check output folder for validated file
3. **Set up monitoring**: Create CloudWatch alarms
4. **Document control numbers**: Record starting values and current values
5. **Coordinate with Reveleer**: Confirm connectivity and test transactions
6. **Train operations team**: Document upload/monitoring procedures
7. **Schedule health checks**: Weekly validation of processing pipeline

## Maintenance

### Regular Tasks

- **Weekly**: Review CloudWatch logs for errors
- **Monthly**: Verify S3 lifecycle policies for old files
- **Quarterly**: Review and update control number ranges
- **Annually**: Review Reveleer partnership agreement

### Updates

To update CloudFormation template:

1. Edit `cft/reveleer-837p-b2bi-stack.yaml`
2. Test in dev: `terraform apply -var-file=b2bi-reveleer.tfvars`
3. Test in QA
4. Deploy to prod during maintenance window
