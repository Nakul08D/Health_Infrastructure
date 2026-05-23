# Quick Start Guide - CoreAPI Production Import

## What Was Created

A complete Terraform configuration for the production CoreAPI infrastructure in:

```
environments/prod/coreapi/
```

Files created:

- `backend.tf` - S3 backend configuration
- `providers.tf` - AWS provider setup
- `variables.tf` - All variable definitions
- `main.tf` - Complete infrastructure definition
- `outputs.tf` - Output values
- `coreapi.tfvars` - Configuration values (with actual DB password)
- `coreapi.tfvars.example` - Template for reference
- `import_all.sh` - Script to import existing resources
- `README.md` - Complete documentation

## Infrastructure Details

**Current Stack:**

- ECS Cluster: coreapi-prod (EC2 launch type)
- ECS Service: 2 tasks running
- ALB: coreapi-prod (HTTP 80 + HTTPS 443)
- RDS: coreapi-prod-db (PostgreSQL 17.4, db.t3.medium)
- Region: us-east-1
- VPC: vpc-032006fdcc7451f0b

**Originally created by CloudFormation:**

- Stack: Infra-ECS-Cluster-coreapi-prod-99c524a8

## Next Steps

### 1. Navigate to Directory

```bash
cd environments/prod/coreapi
```

### 2. Load AWS Credentials

```bash
# From infrastructure root
source ../../../helpers/load-aws-creds.sh
```

### 3. Initialize Terraform

```bash
terraform init
```

### 4. Import Existing Resources

```bash
./import_all.sh
```

This will import:

- ECR repository
- CloudWatch log group
- RDS database
- Security groups (ALB, ECS, RDS)
- Application Load Balancer
- Target group
- Listeners (HTTP + HTTPS)
- ECS cluster
- ECS task definition
- ECS service

### 5. Verify Import

```bash
terraform state list
```

### 6. Review Plan

```bash
terraform plan -var-file=coreapi.tfvars
```

Expected changes:

- Task definition will show drift (environment variables format)
- Service may show drift (due to CloudFormation management)
- New security group for ECS tasks may be created

### 7. Apply if Needed

```bash
# Only if you want to standardize the configuration
terraform apply -var-file=coreapi.tfvars
```

## Important Notes

### Database Password

The actual database password is included in `coreapi.tfvars`.
**Keep this file secure and do not commit to public repositories.**

### Lifecycle Ignores

The configuration ignores changes to:

- Container definitions (managed by CI/CD)
- Desired count (may be changed by auto-scaling)
- RDS password (prevents accidental changes)

### CloudFormation

**Do not delete the CloudFormation stack yet.** Wait until you've:

1. Successfully imported all resources
2. Verified terraform plan shows minimal changes
3. Tested making a small change via Terraform

### Read-Only Mode

You can use Terraform in read-only mode:

```bash
terraform plan -var-file=coreapi.tfvars
terraform state list
terraform show
```

## Troubleshooting

### Import Failed

```bash
# Check what's already imported
terraform state list

# Remove and re-import
terraform state rm aws_resource.name
./import_all.sh
```

### Credentials Error

```bash
# Verify credentials
aws sts get-caller-identity --region us-east-1

# Reload credentials
source ../../../helpers/load-aws-creds.sh
```

### Plan Shows Unexpected Changes

This is normal for imported resources. Review carefully:

- Task definitions often show format differences
- Environment variables may be reordered
- Some CloudFormation-specific attributes may appear

## Monitoring Commands

### View Logs

```bash
aws logs tail /ecs/coreapi-prod --follow --region us-east-1
```

### Check Service Health

```bash
aws ecs describe-services \
  --cluster coreapi-prod \
  --services coreapi-prod \
  --region us-east-1
```

### Check ALB Target Health

```bash
aws elbv2 describe-target-health \
  --target-group-arn arn:aws:elasticloadbalancing:us-east-1:529088256236:targetgroup/ecs-coreapi-prod/33693bfa6bd49412 \
  --region us-east-1
```

## Security Reminder

⚠️ **IMPORTANT**: The `coreapi.tfvars` file contains the production database password.

Best practices:

1. Add `coreapi.tfvars` to `.gitignore` (already done in root)
2. Use environment variables for CI/CD: `export TF_VAR_db_password="..."`
3. Consider using AWS Secrets Manager for sensitive values
4. Rotate passwords regularly

## Support

For questions or issues:

1. Check the README.md in this directory
2. Review the AWS console for current resource state
3. Use `terraform state show aws_resource.name` to inspect resources
