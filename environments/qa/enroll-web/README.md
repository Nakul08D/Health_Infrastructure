# Enroll Web - QA Environment

This Terraform configuration manages the Enroll Web application infrastructure for the QA environment.

## Architecture

- **ECR Repository**: Container image storage for enroll-web
- **ECS Cluster**: Fargate-based cluster for running containers
- **ECS Services**: Two services - Frontend and API (BFF)
- **Application Load Balancer**: Routes traffic to ECS services
  - Port 80: Frontend service
  - Port 81: API service
  - Port 443: HTTPS for Frontend (when enabled)
- **Security Groups**: Controls network access to ALB and ECS tasks
- **CloudWatch Logs**: Centralized logging for the application

## Prerequisites

1. AWS CLI configured with appropriate credentials
2. Terraform >= 1.0
3. Access to the QA AWS account
4. VPC and subnets already provisioned in us-west-1
5. ECS Task Execution Role (`ecsTaskExecutionRole-qa`) created via shared infrastructure

## Usage

### Initialize Terraform

```bash
cd environments/qa/enroll-web
../../../terraform.sh init
```

### Create tfvars file

```bash
cp enroll-web.tfvars.example enroll-web.tfvars
# Edit enroll-web.tfvars with your specific values
```

### Plan Changes

```bash
../../../terraform.sh plan -var-file=enroll-web.tfvars
```

### Apply Changes

```bash
../../../terraform.sh apply -var-file=enroll-web.tfvars
```

### Destroy Infrastructure

```bash
../../../terraform.sh destroy -var-file=enroll-web.tfvars
```

## Configuration Variables

| Variable                  | Description                   | Default                            |
| ------------------------- | ----------------------------- | ---------------------------------- |
| `aws_region`              | AWS region                    | `us-west-1`                        |
| `environment`             | Environment name              | `qa`                               |
| `vpc_id`                  | VPC ID for the QA environment | -                                  |
| `alb_subnet_ids`          | List of subnet IDs            | -                                  |
| `ecr_repository_name`     | ECR repository name           | `enroll-web-qa`                    |
| `ecs_cluster_name`        | ECS cluster name              | `enroll-web-qa-cluster`            |
| `ecs_service_name`        | Frontend service name         | `enroll-web-qa-service`            |
| `ecs_service_name_api`    | API service name              | `enroll-web-qa-api-service`        |
| `container_port_frontend` | Frontend container port       | `3000`                             |
| `container_port_api`      | API container port            | `3001`                             |
| `node_env`                | Node environment              | `qa`                               |
| `vite_api_url`            | Frontend API URL              | `https://qa-enroll.healthy-ms.com` |
| `coreapi_base_url`        | Core API base URL             | `https://qa-api.healthy-ms.com`    |
| `enable_https`            | Enable HTTPS listener         | `false`                            |
| `ssl_certificate_arn`     | ACM certificate ARN           | `""`                               |

## Outputs

| Output                      | Description                                |
| --------------------------- | ------------------------------------------ |
| `ecr_repository_url`        | ECR repository URL for pushing images      |
| `ecs_cluster_name`          | ECS cluster name                           |
| `ecs_service_frontend_name` | Frontend ECS service name                  |
| `ecs_service_api_name`      | API ECS service name                       |
| `alb_dns_name`              | ALB DNS name for accessing the application |
| `frontend_url`              | URL to access the frontend                 |
| `api_url`                   | URL to access the API                      |
| `cloudwatch_log_group_name` | CloudWatch log group for application logs  |

## Deployment

1. Build and push the Docker image to ECR:

   ```bash
   aws ecr get-login-password --region us-west-1 | docker login --username AWS --password-stdin <account-id>.dkr.ecr.us-west-1.amazonaws.com
   docker build -t enroll-web .
   docker tag enroll-web:latest <ecr-repository-url>:latest
   docker push <ecr-repository-url>:latest
   ```

2. Update the `docker_image_tag` variable in your tfvars file if using a specific tag

3. Apply the Terraform configuration to deploy the new image

## Service Architecture

The Enroll Web application consists of two services running from the same container:

1. **Frontend Service** (Port 3000): Serves the React/Vite frontend application
2. **API Service** (Port 3001): Backend-for-Frontend (BFF) API that proxies requests to CoreAPI

Both services are exposed through the ALB on different ports:

- Frontend: `http://<alb-dns>` (port 80)
- API: `http://<alb-dns>:81`

## Notes

- HTTPS is disabled by default until an SSL certificate is provisioned in us-west-1
- The application uses Fargate launch type for serverless container management
- Logs are retained for 30 days in CloudWatch
- Health checks are configured on `/` for frontend and `/api/config` for API
- Both services share the same task definition but are registered to different target groups
