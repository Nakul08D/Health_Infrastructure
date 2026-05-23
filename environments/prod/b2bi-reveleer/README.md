# B2BI Reveleer - Production Environment

This component deploys AWS B2B Data Interchange (B2BI) resources for processing 837P Professional Claims with Reveleer via CloudFormation wrapped in Terraform.

## Architecture

- **Deployment Method**: CloudFormation stack deployed via `aws_cloudformation_stack` Terraform resource
- **S3 Bucket**: Uses existing `qhs-xfer-prod` bucket from `shared` component
- **Trading Partner**: Reveleer (ID: 80882)
- **Transaction Type**: 837P Professional Claims (HIPAA 5010)
- **Environment**: **PRODUCTION** ⚠️
- **Region**: us-east-2

## Resources Created

### B2B Data Interchange Resources (via CloudFormation)

- **Profile**: Organization information for Healthy Mississippi (Production)
- **Transformer**: JSONATA-based 837P validation with Reveleer business rules
- **Capability**: Outbound processing configuration
- **Partnership**: Links profile, capabilities, and Reveleer-specific settings

### S3 Folder Structure

```
qhs-xfer-prod/
├── reveleer/
│   └── outbound/
│       └── 837P/
│           ├── input/    # Upload EDI files here
│           ├── output/   # Validated EDI files
│           └── failed/   # Failed validation
```

## ⚠️ Production Deployment Checklist

Before deploying to production, ensure:

- [ ] Successfully tested in Dev environment
- [ ] Successfully tested in QA environment
- [ ] Verified Reveleer connectivity and credentials
- [ ] Confirmed control number starting values with Reveleer
- [ ] Reviewed CloudWatch logging and alerting setup
- [ ] Confirmed backup and disaster recovery procedures
- [ ] Obtained approval from compliance/security team
- [ ] Scheduled deployment during maintenance window
- [ ] Notified stakeholders of deployment

## Prerequisites

1. **Shared infrastructure must be deployed first**:

   ```bash
   cd ../shared
   terraform plan -var-file=shared.tfvars
   terraform apply -var-file=shared.tfvars
   ```

2. **S3 bucket policies**: Add B2BI permissions to `qhs-xfer-prod` bucket (see "Integration" section)

3. **Test in lower environments first**: Deploy to Dev and QA before Production

## Deployment

### First-Time Setup

1. Copy the example tfvars file:

   ```bash
   cp b2bi-reveleer.tfvars.example b2bi-reveleer.tfvars
   ```

2. **CRITICAL**: Review and update production-specific values:

   ```bash
   vim b2bi-reveleer.tfvars
   ```

3. Verify configuration:
   - `usage_indicator_code = "P"` (Production, not Test)
   - `starting_interchange_control_number` matches Reveleer agreement
   - Email addresses are production contacts

4. Initialize Terraform:
   ```bash
   terraform init
   ```

### Deploy

```bash
# Plan - ALWAYS review the plan carefully
terraform plan -var-file=b2bi-reveleer.tfvars

# Apply - Confirm you're deploying to PRODUCTION
terraform apply -var-file=b2bi-reveleer.tfvars
```

### Using Wrapper Script

```bash
# From repository root
./terraform.sh plan -var-file=b2bi-reveleer.tfvars
./terraform.sh apply -var-file=b2bi-reveleer.tfvars
```

## Integration with Existing Infrastructure

### S3 Bucket Policies

The B2BI service needs permissions on the existing `qhs-xfer-prod` bucket. Add these statements to `../shared/main.tf`:

```hcl
# In the aws_iam_policy_document.qhs_xfer_prod_public_pdf data source, add:

statement {
  sid    = "AllowB2BiReadInput"
  effect = "Allow"

  principals {
    type        = "Service"
    identifiers = ["b2bi.amazonaws.com"]
  }

  actions = [
    "s3:GetObject",
    "s3:GetObjectAttributes"
  ]

  resources = [
    "${aws_s3_bucket.qhs_xfer_prod.arn}/reveleer/outbound/837P/input/*"
  ]

  condition {
    test     = "StringEquals"
    variable = "aws:SourceAccount"
    values   = [data.aws_caller_identity.current.account_id]
  }
}

statement {
  sid    = "AllowB2BiWriteOutput"
  effect = "Allow"

  principals {
    type        = "Service"
    identifiers = ["b2bi.amazonaws.com"]
  }

  actions = [
    "s3:GetObject",
    "s3:DeleteObject",
    "s3:PutObject",
    "s3:AbortMultipartUpload"
  ]

  resources = [
    "${aws_s3_bucket.qhs_xfer_prod.arn}/reveleer/outbound/837P/output/*",
    "${aws_s3_bucket.qhs_xfer_prod.arn}/reveleer/outbound/837P/failed/*"
  ]

  condition {
    test     = "StringEquals"
    variable = "aws:SourceAccount"
    values   = [data.aws_caller_identity.current.account_id]
  }
}
```

## Configuration

### Key Parameters

| Parameter                             | Description                     | Production Value |
| ------------------------------------- | ------------------------------- | ---------------- |
| `usage_indicator_code`                | ISA15: **P**=Production, T=Test | `P` ⚠️           |
| `enable_vendor_folders`               | Use reveleer/ folder structure  | `true`           |
| `validate_edi`                        | Enable strict HIPAA validation  | `true`           |
| `starting_interchange_control_number` | Initial ISA13 control number    | `100000001`      |

### Reveleer-Specific Settings (Hardcoded)

- **Receiver ID**: 80882 (ISA08, GS03, NM109)
- **Payer Name**: EDSCMS (2010BB NM103)
- **Claim Filing**: MB (Medicare Part B)
- **Version**: 005010X222A1
- **Delimiters**: Component (:), Data (\*), Segment (~)

## Usage

### Uploading Claims

Upload EDI files to the input folder:

```bash
aws s3 cp my-claim.txt s3://qhs-xfer-prod/reveleer/outbound/837P/input/
```

### Checking Results

Validated files appear in the output folder:

```bash
aws s3 ls s3://qhs-xfer-prod/reveleer/outbound/837P/output/
```

Failed validations go to the failed folder with error details:

```bash
aws s3 ls s3://qhs-xfer-prod/reveleer/outbound/837P/failed/
```

## Outputs

| Output                    | Description                      |
| ------------------------- | -------------------------------- |
| `profile_id`              | B2B DI Profile ID                |
| `outbound_transformer_id` | Transformer ID                   |
| `outbound_capability_id`  | Capability ID                    |
| `partnership_id`          | Partnership ID                   |
| `trading_partner_id`      | AWS-assigned Trading Partner ID  |
| `s3_input_path`           | Full S3 path for input files     |
| `s3_output_path`          | Full S3 path for validated files |
| `s3_failed_path`          | Full S3 path for failed files    |

## Monitoring

### CloudWatch Logs

B2BI logs are in CloudWatch Logs (when `profile_logging = ENABLED`):

1. Go to CloudWatch > Log groups
2. Find `/aws/b2bi/<profile-id>`
3. Check transformer execution logs

### CloudWatch Alarms (Recommended)

Set up alarms for:

- Failed transformations
- High error rates
- Processing latency
- S3 upload failures

### CloudTrail

All B2BI API calls are logged in CloudTrail for compliance auditing.

## Disaster Recovery

### Backup

- CloudFormation template is version-controlled
- Terraform state is in S3 with versioning enabled
- S3 bucket has versioning enabled for EDI files
- Regular state backups recommended

### Recovery

To recover from stack deletion:

```bash
# Re-deploy from Terraform
terraform plan -var-file=b2bi-reveleer.tfvars
terraform apply -var-file=b2bi-reveleer.tfvars
```

Note: Control numbers will reset to starting values - coordinate with Reveleer.

## Troubleshooting

### Stack Creation Fails

Check CloudFormation console for detailed error messages:

```bash
aws cloudformation describe-stack-events \
  --stack-name reveleer-837p-b2bi-prod \
  --region us-east-2
```

### Validation Errors

1. Check CloudWatch Logs for transformer errors
2. Verify Reveleer-specific fields (Receiver ID = 80882, Payer = EDSCMS)
3. Validate against HIPAA 5010 837P TR3 specification
4. Contact Reveleer support if persistent issues

### S3 Access Denied

Ensure B2BI bucket policies are added to the shared component (see Integration section above).

## Support Contacts

- **AWS Support**: Premium support case
- **Reveleer Support**: edi@reveleer.com
- **Internal**: edi@healthymississippi.com

## References

- [AWS B2BI Documentation](https://docs.aws.amazon.com/b2bi/)
- [HIPAA 5010 837P TR3](https://www.cms.gov/medicare/regulations-guidance/administrative-simplification/hipaa-version-5010)
- [Reveleer Integration Guide](https://www.reveleer.com/)
