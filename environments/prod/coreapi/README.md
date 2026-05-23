# CoreAPI Production Infrastructure

This directory contains Terraform configuration for the CoreAPI production environment, imported from an existing CloudFormation stack.

## Architecture

The production CoreAPI stack consists of:

- **ECS Cluster**: `coreapi-prod` running on EC2 launch type
- **ECS Service**: `coreapi-prod` with 2 tasks
- **Application Load Balancer**: Public-facing ALB with HTTP (80) and HTTPS (443) listeners
- **Target Group**: Routes traffic to ECS tasks on port 3000
- **RDS PostgreSQL**: `coreapi-prod-db` (PostgreSQL 17.4, db.t3.medium)
- **ECR Repository**: `coreapi-prod` for container images
- **Security Groups**: ALB, ECS tasks, and RDS isolation
- **CloudWatch Logs**: `/ecs/coreapi-prod` for container logs

## Prerequisites

1. AWS credentials configured with access to us-east-1
2. Terraform >= 1.0
3. Database password (from existing RDS instance)

## Initial Setup

### 1. Load AWS Credentials

```bash
# From infrastructure root
source helpers/load-aws-creds.sh
```

### 2. Create tfvars File

```bash
cd environments/prod/coreapi
cp coreapi.tfvars.example coreapi.tfvars
```

### 3. Set Database Password

The database password is sensitive and should not be committed. Set it via:

**Option A: Environment Variable**

```bash
export TF_VAR_db_password="YOUR_ACTUAL_PASSWORD"
```

**Option B: In tfvars file** (not recommended for production)

```bash
# Edit coreapi.tfvars and uncomment:
db_password = "YOUR_ACTUAL_PASSWORD"
```

The actual password can be extracted from the task definition environment variable.

### 4. Import Existing Resources

```bash
chmod +x import_all.sh
./import_all.sh
```

This will import all existing AWS resources into Terraform state.

## Configuration

Key configuration values in `coreapi.tfvars`:

| Variable                 | Value                   | Description        |
| ------------------------ | ----------------------- | ------------------ |
| `aws_region`             | `us-east-1`             | AWS region         |
| `vpc_id`                 | `vpc-032006fdcc7451f0b` | Production VPC     |
| `ecs_cluster_name`       | `coreapi-prod`          | ECS cluster name   |
| `alb_name`               | `coreapi-prod`          | Load balancer name |
| `db_instance_identifier` | `coreapi-prod-db`       | RDS instance ID    |
| `certificate_arn`        | ACM certificate         | For HTTPS listener |

## Usage

### Plan Changes

```bash
terraform plan -var-file=coreapi.tfvars
```

### Apply Changes

```bash
terraform apply -var-file=coreapi.tfvars
```

### View State

```bash
terraform state list
terraform show
```

## Important Notes

### Lifecycle Ignores

The configuration ignores changes to:

- **Task Definition**: Container definitions are managed outside Terraform (via CI/CD)
- **Service Desired Count**: May be changed by auto-scaling or manual intervention
- **RDS Password**: Prevents accidental password changes

### CloudFormation Migration

This infrastructure was originally created by CloudFormation stack:

- Stack Name: `Infra-ECS-Cluster-coreapi-prod-99c524a8`
- Stack ID: `arn:aws:cloudformation:us-east-1:529088256236:stack/Infra-ECS-Cluster-coreapi-prod-99c524a8/6e28ffe0-10ae-11f0-8d00-0ec6584f42a9`

**Do not delete the CloudFormation stack** until you've verified Terraform can manage all resources successfully.

### Container Environment Variables

The task definition includes:

- `AWS_REGION`: us-east-1
- `DATABASE_URL`: PostgreSQL connection string
- `S3_BUCKET_NAME`: qhs-xfer-prod
- `SQS_JOB_QUEUE_URL`: Job queue URL

These are embedded in the task definition but can be updated via Terraform.

## Resource ARNs

Key resource identifiers:

```
ECS Cluster:  arn:aws:ecs:us-east-1:529088256236:cluster/coreapi-prod
ECS Service:  arn:aws:ecs:us-east-1:529088256236:service/coreapi-prod/coreapi-prod
Task Def:     arn:aws:ecs:us-east-1:529088256236:task-definition/coreapi-prod:7
ALB:          arn:aws:elasticloadbalancing:us-east-1:529088256236:loadbalancer/app/coreapi-prod/a3ad8a562e548199
Target Group: arn:aws:elasticloadbalancing:us-east-1:529088256236:targetgroup/ecs-coreapi-prod/33693bfa6bd49412
RDS:          coreapi-prod-db.c6fgsiyocqvk.us-east-1.rds.amazonaws.com:5432
ECR:          529088256236.dkr.ecr.us-east-1.amazonaws.com/coreapi-prod
```

## Monitoring

### CloudWatch Logs

```bash
aws logs tail /ecs/coreapi-prod --follow --region us-east-1
```

### Service Status

```bash
aws ecs describe-services \
  --cluster coreapi-prod \
  --services coreapi-prod \
  --region us-east-1
```

### Target Health

```bash
aws elbv2 describe-target-health \
  --target-group-arn arn:aws:elasticloadbalancing:us-east-1:529088256236:targetgroup/ecs-coreapi-prod/33693bfa6bd49412 \
  --region us-east-1
```

## Outputs

After applying, Terraform provides:

- `ecs_cluster_name`: ECS cluster name
- `ecs_service_name`: ECS service name
- `alb_dns_name`: Load balancer DNS
- `rds_endpoint`: Database endpoint
- `ecr_repository_url`: Container registry URL
- Security group IDs for ALB, ECS, and RDS

## Troubleshooting

### Import Failures

If imports fail, resources may already be in state:

```bash
terraform state list
```

To re-import:

```bash
terraform state rm aws_resource.name
./import_all.sh
```

### Task Definition Drift

The task definition will show drift because:

- CloudFormation may manage some attributes
- Image tags change with deployments
- Environment variables may differ

This is expected. Use `lifecycle.ignore_changes` to prevent unwanted updates.

### Database Connection

Verify database connectivity from ECS tasks:

```bash
# Get task ID
TASK_ID=$(aws ecs list-tasks --cluster coreapi-prod --region us-east-1 --query 'taskArns[0]' --output text)

# Check task details
aws ecs describe-tasks --cluster coreapi-prod --tasks $TASK_ID --region us-east-1
```

## Security Considerations

1. **Database Password**: Never commit to version control
2. **Security Groups**: Restrict RDS access to ECS tasks only
3. **ALB**: HTTPS enabled with ACM certificate
4. **IAM Roles**: Use least-privilege policies
5. **Deletion Protection**: Enabled on ALB and RDS

## Maintenance

### Updating Task Definition

Task definitions are typically updated via CI/CD. To update manually:

```bash
# Update image tag in tfvars
ecr_image_tag = "v1.2.3"

# Apply
terraform apply -var-file=coreapi.tfvars
```

### Scaling

To change desired task count:

```bash
# Update in tfvars
ecs_desired_count = 4

# Apply
terraform apply -var-file=coreapi.tfvars
```

Or use AWS CLI for immediate scaling:

```bash
aws ecs update-service \
  --cluster coreapi-prod \
  --service coreapi-prod \
  --desired-count 4 \
  --region us-east-1
```

## Related Resources

- S3 Bucket: `qhs-xfer-prod`
- SQS Queue: `QHSCOREAPIJOBRUNNER-PROD`
- IAM Roles: `ecsTaskExecutionRole`

These are referenced but not managed by this Terraform configuration.
