# Enroll Web Infrastructure

This directory contains Terraform configuration for the Enroll Web application infrastructure in the dev environment.

## Architecture

The Enroll Web application consists of:

- **Frontend**: React application running on port 3000
- **Backend API (BFF)**: Backend-for-Frontend API running on port 3001
- Both services run in the same ECS task definition with two separate ECS services

### Components

- **ECS Cluster**: `enroll-web-dev` - Hosts both frontend and API services
- **ECS Services**:
  - `enroll-web-dev` - Frontend service
  - `enroll-web-dev-api` - API service
- **Task Definition**: `enroll-web-dev` - Defines both containers (ports 3000 and 3001)
- **Application Load Balancer**: `enroll-web-dev` - Routes traffic to services
  - Port 80/443 → Frontend (enroll-web-tg)
  - Port 81 → API (enroll-web-dev-api)
- **Target Groups**:
  - `enroll-web-tg` - Frontend target group
  - `enroll-web-dev-api` - API target group
- **ECR Repository**: `enroll-web-dev` - Stores Docker images
- **CloudWatch Logs**: `/ecs/enroll-web-dev` - Application logs

### Network Architecture

```
Internet
    │
    ├─ Port 80/443 (HTTPS) ──┐
    └─ Port 81 (HTTP) ────────┤
                              │
                         [ALB: enroll-web-dev]
                              │
                    ┌─────────┴─────────┐
                    │                   │
            [TG: enroll-web-tg]  [TG: enroll-web-dev-api]
                    │                   │
                    └─────────┬─────────┘
                              │
                    [ECS Cluster: enroll-web-dev]
                              │
                    ┌─────────┴─────────┐
                    │                   │
        [Service: enroll-web-dev]  [Service: enroll-web-dev-api]
                    │                   │
                    └─────────┬─────────┘
                              │
                    [Task: enroll-web-dev]
                    Container: enroll-web
                    - Port 3000 (Frontend)
                    - Port 3001 (API)
```

## Prerequisites

- AWS CLI configured with appropriate credentials
- Terraform >= 1.0
- Access to the AWS account (529088256236)
- S3 bucket for Terraform state: `terraform-state-bucket-dev1925`
- DynamoDB table for state locking: `terraform-locks-dev`

## Setup

### 1. Initialize Terraform

```bash
cd environments/dev/enroll-web

# Load AWS credentials
source ../../../helpers/load-aws-creds.sh

# Initialize Terraform
terraform init
```

### 2. Create tfvars file

```bash
cp enroll-web.tfvars.example enroll-web.tfvars
# Edit enroll-web.tfvars with your specific values if needed
```

### 3. Import Existing Resources

Since this infrastructure already exists in AWS, you need to import the existing resources before managing them with Terraform:

```bash
./import_all.sh enroll-web.tfvars
```

This script will:

- Discover all existing AWS resources
- Import them into Terraform state
- Prepare the infrastructure for Terraform management

### 4. Verify Configuration

```bash
../../../terraform.sh plan -var-file=enroll-web.tfvars
```

Review the plan output to ensure no unexpected changes.

### 5. Apply Changes (if needed)

```bash
../../../terraform.sh apply -var-file=enroll-web.tfvars
```

## Configuration Variables

Key variables defined in `enroll-web.tfvars`:

### AWS Configuration

- `aws_region`: AWS region (us-east-2)
- `environment`: Environment name (dev)
- `aws_account_id`: AWS account ID

### ECS Configuration

- `ecs_cluster_name`: Name of ECS cluster
- `ecs_service_name`: Frontend service name
- `ecs_service_name_api`: API service name
- `ecs_task_family`: Task definition family name
- `ecs_task_cpu`: CPU units (512)
- `ecs_task_memory`: Memory in MB (1024)

### Container Configuration

- `container_port_frontend`: Frontend port (3000)
- `container_port_api`: API port (3001)
- `docker_image_tag`: Docker image tag to deploy

### Load Balancer

- `alb_name`: Application Load Balancer name
- `target_group_name_frontend`: Frontend target group
- `target_group_name_api`: API target group
- `ssl_certificate_arn`: SSL certificate for HTTPS

### Application Environment

- `node_env`: Node environment (development)
- `vite_api_url`: Frontend API URL
- `coreapi_base_url`: Core API base URL

## Outputs

After applying, you can view outputs:

```bash
terraform output
```

Available outputs:

- `ecr_repository_url`: ECR repository URL for Docker images
- `ecs_cluster_id`: ECS cluster ID
- `alb_dns_name`: ALB DNS name for accessing the application
- `alb_arn`: ALB ARN
- `target_group_frontend_arn`: Frontend target group ARN
- `target_group_api_arn`: API target group ARN

## Accessing the Application

The application is accessible via:

- **Frontend**: https://dev-enroll.healthy-ms.com (Port 443/80)
- **API**: http://enroll-web-dev-1433915305.us-east-2.elb.amazonaws.com:81 (Port 81)

## Deployment

To deploy a new version:

1. Build and push Docker image to ECR:

   ```bash
   aws ecr get-login-password --region us-east-2 | docker login --username AWS --password-stdin 529088256236.dkr.ecr.us-east-2.amazonaws.com

   docker build -t enroll-web-dev .
   docker tag enroll-web-dev:latest 529088256236.dkr.ecr.us-east-2.amazonaws.com/enroll-web-dev:latest
   docker push 529088256236.dkr.ecr.us-east-2.amazonaws.com/enroll-web-dev:latest
   ```

2. Update ECS service to deploy new task:

   ```bash
   aws ecs update-service \
     --cluster enroll-web-dev \
     --service enroll-web-dev \
     --force-new-deployment \
     --region us-east-2

   aws ecs update-service \
     --cluster enroll-web-dev \
     --service enroll-web-dev-api \
     --force-new-deployment \
     --region us-east-2
   ```

## Monitoring

### CloudWatch Logs

View application logs:

```bash
aws logs tail /ecs/enroll-web-dev --follow --region us-east-2
```

### ECS Service Status

Check service health:

```bash
aws ecs describe-services \
  --cluster enroll-web-dev \
  --services enroll-web-dev enroll-web-dev-api \
  --region us-east-2
```

### Container Insights

Container Insights is enabled on the ECS cluster for advanced monitoring.

## Troubleshooting

### Import Failures

If resources fail to import:

1. Check that resource names match in AWS
2. Verify AWS credentials are configured
3. Review the error messages in the import script output

### Plan Shows Unexpected Changes

After import, if `terraform plan` shows changes:

1. Review the differences carefully
2. Common differences:
   - Tags may need adjustment
   - Some computed values might differ
3. Update variables in tfvars file to match existing resources

### Service Not Starting

Check ECS service events:

```bash
aws ecs describe-services \
  --cluster enroll-web-dev \
  --services enroll-web-dev \
  --region us-east-2 \
  --query 'services[0].events[0:5]'
```

Check task logs:

```bash
aws logs tail /ecs/enroll-web-dev --follow --region us-east-2
```

## State Management

- **State Location**: S3 bucket `terraform-state-bucket-dev1925`
- **State Key**: `enroll-web/terraform.tfstate`
- **State Locking**: DynamoDB table `terraform-locks-dev`

To view current state:

```bash
terraform state list
terraform state show aws_ecs_service.frontend
```

## Maintenance

### Updating Task Definition

When updating the task definition (CPU, memory, environment variables):

1. Update variables in `enroll-web.tfvars`
2. Run `terraform plan` to review changes
3. Run `terraform apply` to deploy changes

### Scaling Services

To change the number of running tasks:

1. Update `ecs_desired_count_frontend` or `ecs_desired_count_api` in tfvars
2. Apply changes with Terraform

Note: The `ignore_changes = [desired_count]` lifecycle rule allows manual scaling without Terraform reverting it.

## Related Resources

- Core API: `../coreapi/`
- Claims Web: `../claims-web/`
- Shared Resources: `../shared/`
- Infrastructure Helpers: `../../../helpers/`

## Security

- ALB security group allows HTTP (80, 81) and HTTPS (443) from internet
- ECS tasks use IAM role `ecsTaskExecutionRole` for AWS service access
- Container images stored in ECR with encryption
- SSL certificate configured for HTTPS traffic

## Support

For issues or questions:

1. Check CloudWatch logs for application errors
2. Review ECS service events
3. Verify task definition configuration
4. Check target group health status
