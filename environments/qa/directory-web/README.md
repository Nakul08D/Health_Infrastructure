# Directory Web - QA Environment

This Terraform configuration manages the Directory Web application infrastructure for the QA environment.

## Architecture

- **ECR Repository**: Container image storage for directory-web
- **ECS Cluster**: Fargate-based cluster for running containers
- **ECS Service**: Manages the directory-web container deployment
- **Application Load Balancer**: Routes traffic to the ECS service
- **Security Groups**: Controls network access to ALB and ECS tasks
- **CloudWatch Logs**: Centralized logging for the application

## Prerequisites

1. AWS CLI configured with appropriate credentials
2. Terraform >= 1.0
3. Access to the QA AWS account
4. VPC and subnets already provisioned in us-west-1

## Usage

### Initialize Terraform

```bash
cd environments/qa/directory-web
../../../terraform.sh init
```

### Create tfvars file

```bash
cp directory-web.tfvars.example directory-web.tfvars
# Edit directory-web.tfvars with your specific values
```

### Plan Changes

```bash
../../../terraform.sh plan -var-file=directory-web.tfvars
```

### Apply Changes

```bash
../../../terraform.sh apply -var-file=directory-web.tfvars
```

### Destroy Infrastructure

```bash
../../../terraform.sh destroy -var-file=directory-web.tfvars
```

## Configuration Variables

| Variable               | Description                   | Default         |
| ---------------------- | ----------------------------- | --------------- |
| `aws_region`           | AWS region                    | `us-west-1`     |
| `environment`          | Environment name              | `qa`            |
| `vpc_id`               | VPC ID for the QA environment | -               |
| `subnet_ids`           | List of subnet IDs            | -               |
| `app_name`             | Application name              | `directory-web` |
| `container_port`       | Container port                | `80`            |
| `desired_count`        | Number of ECS tasks           | `1`             |
| `task_cpu`             | Task CPU units                | `256`           |
| `task_memory`          | Task memory (MB)              | `512`           |
| `container_image`      | Docker image to deploy        | `nginx:latest`  |
| `vite_keycloak_url`    | Keycloak URL                  | -               |
| `vite_keycloak_realm`  | Keycloak realm                | `qualexa`       |
| `vite_keycloak_client` | Keycloak client ID            | `directory-web` |
| `vite_api_base_url`    | API base URL                  | -               |
| `vite_environment`     | Environment identifier        | `qa`            |
| `enable_https`         | Enable HTTPS listener         | `false`         |
| `certificate_arn`      | ACM certificate ARN           | `""`            |

## Outputs

| Output                      | Description                                |
| --------------------------- | ------------------------------------------ |
| `ecr_repository_url`        | ECR repository URL for pushing images      |
| `ecs_cluster_name`          | ECS cluster name                           |
| `ecs_service_name`          | ECS service name                           |
| `alb_dns_name`              | ALB DNS name for accessing the application |
| `cloudwatch_log_group_name` | CloudWatch log group for application logs  |

## Deployment

1. Build and push the Docker image to ECR:

   ```bash
   aws ecr get-login-password --region us-west-1 | docker login --username AWS --password-stdin <account-id>.dkr.ecr.us-west-1.amazonaws.com
   docker build -t directory-web .
   docker tag directory-web:latest <ecr-repository-url>:latest
   docker push <ecr-repository-url>:latest
   ```

2. Update the `container_image` variable in your tfvars file with the ECR image URL

3. Apply the Terraform configuration to deploy the new image

## Notes

- HTTPS is disabled by default until an SSL certificate is provisioned in us-west-1
- The application uses Fargate launch type for serverless container management
- Logs are retained for 30 days in CloudWatch
- Health checks are configured on the root path `/`
