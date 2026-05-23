# Data Pipelines Python - Production

This Terraform configuration manages the production Data Pipelines Python infrastructure, including:

- ECS EC2 cluster and service
- ECR container registry
- Application Load Balancer
- CloudWatch logging
- AWS Secrets Manager integration

## Architecture

```
┌─────────────────────────────────────────┐
│      Application Load Balancer          │
│        (Data-Pipeline-Python-Prod)      │
└────────────────┬────────────────────────┘
                 │
         ┌───────┴────────┐
         │                │
    ┌────v─────┐    ┌────v─────┐
    │ ECS Task │    │ ECS Task │
    │ (EC2)    │    │ (EC2)    │
    └──────────┘    └──────────┘
         │                │
         └───────┬────────┘
                 │
         ┌───────v──────────┐
         │ CloudWatch Logs  │
         │ /ecs/data-...    │
         └──────────────────┘

Supporting Services:
├─ ECR Repository (data-pipelines-python-prod)
├─ Secrets Manager (data-pipelines-python-prod)
└─ Security Groups (ALB + ECS)
```

## Prerequisites

1. AWS credentials configured and loaded:

   ```bash
   source ../../../helpers/load-aws-creds.sh
   ```

2. Terraform >= 1.0

3. S3 backend must exist:
   - Bucket: `terraform-state-bucket-prod1925`
   - Region: `us-east-1`
   - DynamoDB table: `terraform-locks-prod`

## Setup

1. Copy example variables:

   ```bash
   cp data-pipelines-python.tfvars.example data-pipelines-python.tfvars
   ```

2. Edit `data-pipelines-python.tfvars` with your values (VPC ID, subnet IDs, etc.)

3. Initialize Terraform:

   ```bash
   ../../../terraform.sh init
   ```

4. Import existing resources:

   ```bash
   bash import_all.sh
   ```

## Usage

### Plan

```bash
../../../terraform.sh plan -var-file=data-pipelines-python.tfvars
```

### Apply

```bash
../../../terraform.sh apply -var-file=data-pipelines-python.tfvars
```

### View Outputs

```bash
../../../terraform.sh output
```

## Importing Existing Infrastructure

The `import_all.sh` script imports all existing AWS resources into Terraform state:

```bash
bash import_all.sh
```

This imports:

- ECR repository
- CloudWatch log group
- IAM task roles
- ECS cluster
- ECS task definition
- ECS service
- Application Load Balancer
- Target group
- Security groups
- Listeners

## Resources

- **ECS Cluster**: `Data-Pipeline-Python-Prod`
- **ECS Service**: `data-pipelines-python-Prod-service-yud1evuo`
- **ECR Repository**: `data-pipelines-python-prod`
- **Load Balancer**: `Data-Pipeline-Python-Prod`
- **Log Group**: `/ecs/data-pipelines-python-Prod`

## Monitoring

View logs:

```bash
aws logs tail /ecs/data-pipelines-python-Prod --follow --region us-east-1
```

## Notes

- VPC: `vpc-032006fdcc7451f0b`
- Region: `us-east-1`
- Container port: `8000`
- Health check path: `/health`

## Files

- `main.tf` - Resource definitions
- `variables.tf` - Input variables
- `outputs.tf` - Output values
- `providers.tf` - AWS provider configuration
- `backend.tf` - S3 backend configuration
- `import_all.sh` - Import script for existing resources
- `data-pipelines-python.tfvars.example` - Example variables file
