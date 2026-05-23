# Keycloak - QA Environment

This Terraform configuration manages the Keycloak identity and access management infrastructure for the QA environment.

## Architecture

- **ECS Cluster**: Fargate-based cluster for running Keycloak containers
- **ECS Service**: Manages Keycloak container deployment with auto-scaling
- **RDS PostgreSQL**: Managed database for Keycloak data persistence
- **Application Load Balancer**: Routes traffic to ECS service
- **Security Groups**: Controls network access to ALB, ECS tasks, and RDS
- **Secrets Manager**: Stores database and admin passwords securely
- **CloudWatch Logs**: Centralized logging for the application
- **Auto Scaling**: CPU and memory-based scaling policies

## Prerequisites

1. AWS CLI configured with appropriate credentials
2. Terraform >= 1.0
3. Access to the QA AWS account
4. VPC and subnets already provisioned in us-west-1
5. (Optional) ACM certificate for HTTPS

## Usage

### Initialize Terraform

```bash
cd environments/qa/keycloak
../../../terraform.sh init
```

### Create tfvars file

```bash
cp keycloak.tfvars.example keycloak.tfvars
# Edit keycloak.tfvars with your specific values
# IMPORTANT: Change the db_password and keycloak_admin_password
```

### Plan Changes

```bash
../../../terraform.sh plan -var-file=keycloak.tfvars
```

### Apply Changes

```bash
../../../terraform.sh apply -var-file=keycloak.tfvars
```

### Destroy Infrastructure

```bash
../../../terraform.sh destroy -var-file=keycloak.tfvars
```

## Configuration Variables

### AWS Configuration

| Variable              | Description                   | Default                        |
| --------------------- | ----------------------------- | ------------------------------ |
| `aws_region`          | AWS region                    | `us-west-1`                    |
| `environment`         | Environment name              | `qa`                           |
| `vpc_id`              | VPC ID for the QA environment | -                              |
| `availability_zones`  | List of AZs for deployment    | `["us-west-1a", "us-west-1b"]` |
| `acm_certificate_arn` | ACM certificate ARN for HTTPS | `""`                           |

### RDS Configuration

| Variable               | Description                   | Default          |
| ---------------------- | ----------------------------- | ---------------- |
| `db_name`              | Database name                 | `keycloak`       |
| `db_username`          | Database username             | `keycloak_admin` |
| `db_password`          | Database password (sensitive) | -                |
| `db_engine_version`    | PostgreSQL version            | `16.1`           |
| `db_instance_class`    | RDS instance type             | `db.t3.micro`    |
| `db_allocated_storage` | Storage in GB                 | `20`             |
| `db_multi_az`          | Enable Multi-AZ               | `false`          |

### Keycloak Configuration

| Variable                  | Description                | Default                              |
| ------------------------- | -------------------------- | ------------------------------------ |
| `keycloak_image`          | Docker image               | `quay.io/keycloak/keycloak:24.0.1`   |
| `keycloak_hostname`       | Keycloak hostname          | `keymaster-qa.qualexahealthcare.com` |
| `keycloak_admin_user`     | Admin username             | `admin`                              |
| `keycloak_admin_password` | Admin password (sensitive) | -                                    |

### ECS Configuration

| Variable               | Description                | Default |
| ---------------------- | -------------------------- | ------- |
| `ecs_cpu`              | CPU units                  | `512`   |
| `ecs_memory`           | Memory in MB               | `1024`  |
| `ecs_desired_count`    | Desired task count         | `2`     |
| `ecs_max_capacity`     | Max tasks for auto-scaling | `4`     |
| `ecs_assign_public_ip` | Assign public IPs          | `true`  |

## Outputs

| Output                      | Description                         |
| --------------------------- | ----------------------------------- |
| `alb_dns_name`              | ALB DNS name for accessing Keycloak |
| `keycloak_url`              | Full URL to access Keycloak         |
| `rds_endpoint`              | RDS database endpoint               |
| `ecs_cluster_name`          | ECS cluster name                    |
| `ecs_service_name`          | ECS service name                    |
| `db_password_secret_arn`    | ARN of DB password secret           |
| `admin_password_secret_arn` | ARN of admin password secret        |
| `cloudwatch_log_group`      | CloudWatch log group name           |

## Security Considerations

1. **Passwords**: Both `db_password` and `keycloak_admin_password` must meet complexity requirements:

   - At least 12 characters
   - At least one uppercase letter
   - At least one lowercase letter
   - At least one digit
   - At least one special character

2. **HTTPS**: It's strongly recommended to provision an ACM certificate and configure HTTPS for production use.

3. **Secrets**: Passwords are stored in AWS Secrets Manager and injected into containers at runtime.

4. **Network Security**:
   - ALB accepts traffic on ports 80 and 443
   - ECS tasks only accept traffic from ALB
   - RDS only accepts traffic from ECS tasks

## Auto Scaling

The ECS service is configured with auto-scaling based on:

- CPU utilization (default threshold: 70%)
- Memory utilization (default threshold: 80%)

The service will scale between `ecs_desired_count` and `ecs_max_capacity` tasks.

## Clustering

Keycloak is configured for clustering with JGroups on port 7800. Multiple tasks can communicate with each other for session replication and cache synchronization.

## Health Checks

- ALB health checks target the `/health/ready` endpoint on port 9000
- Keycloak's health endpoint is enabled via `KC_HEALTH_ENABLED=true`

## Notes

- HTTPS is disabled by default until an SSL certificate is provisioned in us-west-1
- The application uses Fargate launch type for serverless container management
- Logs are retained for 30 days in CloudWatch
- RDS backups are retained for 7 days
- Final snapshot is skipped for QA environment to speed up teardown
