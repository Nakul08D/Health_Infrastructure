# Claims Web - QA Environment

This Terraform configuration manages the Claims Web application infrastructure for the QA environment.

## Resources Managed

- **ECR Repository**: Container registry for Claims Web QA images
- **ECS Cluster**: Fargate cluster for running the application
- **ECS Service**: Service configuration with load balancer integration
- **ECS Task Definition**: Container configuration with environment variables
- **Application Load Balancer**: Public-facing load balancer
- **Security Groups**: ALB and ECS task security groups
- **CloudWatch Log Group**: Application logging

## Prerequisites

1. AWS CLI configured with appropriate credentials
2. Terraform >= 1.0
3. Shared infrastructure deployed (environments/qa/shared)
4. Docker image pushed to ECR repository

## Usage

1. Copy the example tfvars file:

   ```bash
   cp claims-web.tfvars.example claims-web.tfvars
   ```

2. Edit `claims-web.tfvars` with your actual values

3. Initialize Terraform:

   ```bash
   cd environments/qa/claims-web
   ../../../terraform.sh init
   ```

4. Plan the changes:

   ```bash
   ../../../terraform.sh plan -var-file=claims-web.tfvars
   ```

5. Apply the changes:
   ```bash
   ../../../terraform.sh apply -var-file=claims-web.tfvars
   ```

## State Management

State is stored in S3 at:

- Bucket: `terraform-state-bucket-dev1925`
- Key: `qa/claims-web/terraform.tfstate`
- Region: `us-east-2`

## Environment Variables

The following environment variables are configured for the container:

- `VITE_APP_ENV`: Application environment (qa)
- `VITE_KEYCLOAK_URL`: Keycloak authentication URL
- `VITE_KEYCLOAK_REALM`: Keycloak realm
- `VITE_KEYCLOAK_CLIENT_ID`: Keycloak client ID
- `VITE_API_BASE_URL`: Backend API URL
- `VITE_CMS_PROVIDER_DIRECTORY_URL`: CMS provider directory PDF URL

## Notes

- Uses Fargate launch type for serverless container management
- HTTPS is disabled by default until SSL certificate is provisioned in us-west-1
- Health check path is set to "/" for the frontend application
