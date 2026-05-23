# Data Pipelines Python - QA Environment

This Terraform configuration manages the Data Pipelines Python application infrastructure for the QA environment.

## Resources Managed

- **ECR Repository**: Container registry for Data Pipelines Python QA images
- **ECS Cluster**: Fargate cluster for running the application
- **ECS Service**: Service configuration with load balancer integration
- **ECS Task Definition**: Container configuration with environment variables and secrets
- **Application Load Balancer**: Public-facing load balancer
- **Security Groups**: ALB and ECS task security groups
- **CloudWatch Log Group**: Application logging
- **Secrets Manager Secret**: Application configuration secrets

## Prerequisites

1. AWS CLI configured with appropriate credentials
2. Terraform >= 1.0
3. Shared infrastructure deployed (environments/qa/shared)
4. Docker image pushed to ECR repository

## Usage

1. Copy the example tfvars file:

   ```bash
   cp data-pipelines-python.tfvars.example data-pipelines-python.tfvars
   ```

2. Edit `data-pipelines-python.tfvars` with your actual values (especially secrets)

3. Initialize Terraform:

   ```bash
   cd environments/qa/data-pipelines-python
   ../../../terraform.sh init
   ```

4. Plan the changes:

   ```bash
   ../../../terraform.sh plan -var-file=data-pipelines-python.tfvars
   ```

5. Apply the changes:
   ```bash
   ../../../terraform.sh apply -var-file=data-pipelines-python.tfvars
   ```

## State Management

State is stored in S3 at:

- Bucket: `terraform-state-bucket-dev1925`
- Key: `qa/data-pipelines-python/terraform.tfstate`
- Region: `us-east-2`

## Secrets Management

The application uses AWS Secrets Manager for sensitive configuration. The following secrets are injected into the container:

- API configuration (API_ENV, API_HOST, API_PORT)
- SFTP credentials for various vendors (Connecture, Medwatch, Reveleer, VBA)
- CoreAPI base URL
- S3 bucket configuration
- SQS queue configuration

## Notes

- Uses Fargate launch type for serverless container management
- HTTPS is disabled by default until SSL certificate is provisioned in us-west-1
- Health check path is set to "/health"
- Secrets should be populated in the tfvars file before applying
