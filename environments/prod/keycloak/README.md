# Keycloak Infrastructure (prod)

A sustainable, production-ready Keycloak deployment on AWS using modern cloud-native practices.

## Overview

This configuration deploys Keycloak with high availability, scalability, and security best practices optimized for production workloads:

- **ECS Fargate**: Container-based deployment for automatic scaling and simplified operations
- **RDS PostgreSQL**: Managed database with automated backups and Multi-AZ support (enabled by default)
- **Application Load Balancer**: Distributes traffic across ECS tasks with health checks
- **Auto Scaling**: Automatic scaling based on CPU and memory utilization
- **Secrets Manager**: Secure storage of database and admin passwords
- **CloudWatch Logs**: Centralized logging for monitoring and debugging
- **Container Insights**: Enhanced ECS monitoring with CloudWatch
- **High Availability**: Multi-AZ deployment across 2+ availability zones

## Architecture

```text
Internet (HTTPS/TLS 1.2+)
    |
    v
Application Load Balancer (ALB) - Deletion protection enabled
    |
    ├── ECS Task 1 (Keycloak) - AZ1
    ├── ECS Task 2 (Keycloak) - AZ2
    ├── ECS Task 3 (Keycloak) - AZ1/AZ2
    └── Auto-scaled up to 6+ tasks
    |
    v
RDS PostgreSQL Database (Multi-AZ enabled, encrypted, automated backups 30 days)
```

### Key Components

1. **ECS Fargate Cluster**: Serverless container orchestration

   - Minimum 3 tasks for high availability (configurable up to 6+)
   - Health checks on Keycloak's `/health/ready` endpoint
   - Container Insights monitoring enabled
   - Rolling deployments with zero downtime

2. **RDS PostgreSQL Database**:

   - Multi-AZ deployment (enabled by default in prod)
   - Automated daily backups (30-day retention in production)
   - Encrypted storage (gp3 volumes with 3000 IOPS)
   - CloudWatch log exports
   - Automatic failover to standby instance

3. **Application Load Balancer**:

   - HTTP/HTTPS traffic distribution
   - Deletion protection enabled for production
   - Target group with health checks
   - Cross-zone load balancing
   - SSL/TLS termination (when certificate configured)

4. **Security**:
   - Isolated security groups for each component
   - Passwords stored in AWS Secrets Manager
   - RDS only accessible from ECS tasks
   - ALB only accepts traffic on ports 80/443
   - TLS 1.2+ enforced for HTTPS connections

## Prerequisites

Before deploying, ensure you have:

1. AWS credentials configured (with appropriate IAM permissions)
2. Terraform installed (>= 1.0)
3. S3 bucket for Terraform state storage
4. DynamoDB table for state locking
5. Existing VPC with subnets in at least 2 availability zones
6. ACM certificate for HTTPS (strongly recommended for production)

## Usage

### 1. Copy and configure variables

```bash
cd environments/prod/keycloak
cp keycloak.tfvars.example keycloak.tfvars
```

Edit `keycloak.tfvars` with your production values:

```hcl
aws_region              = "us-east-1"
environment             = "prod"
aws_account_id          = "123456789012"
vpc_id                  = "vpc-xxxxx"
availability_zones      = ["us-east-1a", "us-east-1b"]

# Keycloak Configuration
keycloak_hostname       = "keycloak.yourdomain.com"
keycloak_admin_password = "SecurePassword123!"

# SSL/TLS (REQUIRED for production)
acm_certificate_arn     = "arn:aws:acm:us-east-1:123456789012:certificate/xxxxx"

# Database Configuration (Production-optimized)
db_password             = "DBSecurePassword123!"
db_instance_class       = "db.t3.small"  # Increase based on load
db_allocated_storage    = 100
db_multi_az             = true           # IMPORTANT
db_backup_retention_days = 30

# ECS Configuration (Production-optimized)
ecs_cpu                 = 1024
ecs_memory              = 2048
ecs_desired_count       = 3              # High availability minimum
ecs_max_capacity        = 6              # Allow scaling
```

### 2. Initialize Terraform

```bash
terraform init -backend-config=backend.tfvars
```

### 3. Plan and Apply

```bash
terraform plan -var-file=keycloak.tfvars
terraform apply -var-file=keycloak.tfvars
```

## Configuration Reference

### RDS Database (Production)

- **Engine**: PostgreSQL 16.1 (configurable via db_engine_version)
- **Instance Class**: db.t3.small (default; increase to db.t3.medium or higher for production load)
- **Storage**: 100 GB gp3 (configurable, increase based on usage)
- **IOPS**: 3000 (configurable)
- **Backup Retention**: 30 days (production standard)
- **Multi-AZ**: Enabled (automatic failover)
- **Encryption**: Enabled by default
- **Final Snapshot**: Always created before deletion

### ECS Service (Production)

- **Launch Type**: Fargate (serverless)
- **CPU**: 1024 (1 vCPU minimum for production)
- **Memory**: 2048 MB (2 GB minimum)
- **Desired Count**: 3 tasks minimum for high availability
- **Max Capacity**: 6 tasks (auto-scaling)
- **Health Checks**: Every 30 seconds with 60-second grace period

### Auto Scaling Policies (Production)

- **CPU Threshold**: 70% (adjustable)
- **Memory Threshold**: 80% (adjustable)
- **Min Tasks**: 3 (high availability)
- **Max Tasks**: 6 (configurable higher)

## Outputs

After applying, the following outputs are available:

```bash
terraform output

# Key outputs:
keycloak_url              # HTTPS URL to access Keycloak
alb_dns_name              # ALB DNS name for CNAME configuration
rds_endpoint              # RDS database endpoint
ecs_cluster_name          # ECS cluster name
cloudwatch_log_group      # Log group for ECS logs
db_password_secret_arn    # Secrets Manager reference
```

## Production Best Practices

### HTTPS Configuration (REQUIRED)

1. **Create or import certificate in ACM**:

   ```bash
   # If you have an existing certificate
   aws acm import-certificate --certificate-body file://certificate.pem \
     --certificate-chain file://chain.pem --private-key file://key.pem
   ```

2. **Update keycloak.tfvars with certificate ARN**:

   ```hcl
   acm_certificate_arn = "arn:aws:acm:us-east-1:123456789012:certificate/xxxxx"
   ```

3. **HTTP will automatically redirect to HTTPS**

### Health Check Monitoring

View Keycloak logs in CloudWatch:

```bash
aws logs tail /ecs/prod-keycloak --follow
```

Access CloudWatch Container Insights:

- AWS Console → ECS → Clusters → `prod-keycloak-cluster` → Container Insights

### Backup Strategy

Database backups are automatically created daily:

```bash
# List available snapshots
aws rds describe-db-snapshots --db-instance-identifier prod-keycloak-db

# Create manual snapshot before major updates
aws rds create-db-snapshot --db-instance-identifier prod-keycloak-db \
  --db-snapshot-identifier prod-keycloak-backup-$(date +%s)
```

### Scaling & Sizing Recommendations

For production workloads:

- **Low Load** (< 100 logins/sec): db.t3.small, 1024 CPU, 2048 MB, 3 tasks
- **Medium Load** (100-500 logins/sec): db.t3.medium, 2048 CPU, 4096 MB, 4-5 tasks
- **High Load** (500+ logins/sec): db.m6i.large+, 4096 CPU, 8192 MB, 6+ tasks

CPU allocation per activity:

- 15 password-based logins/sec = 1 vCPU
- 120 refresh token requests/sec = 1 vCPU
- 120 client credential grants/sec = 1 vCPU

## Monitoring

### CloudWatch Logs

View ECS logs:

```bash
aws logs tail /ecs/prod-keycloak --follow
aws logs tail /ecs/prod-keycloak --since 1h  # Last hour
```

### Container Insights

ECS Container Insights provides:

- Task-level CPU and memory utilization
- Container performance metrics
- Service-level monitoring
- Automatic anomaly detection

### ALB Health Checks

Monitor target health:

```bash
aws elbv2 describe-target-health \
  --target-group-arn $(terraform output -raw alb_target_group_arn)
```

## Updating Keycloak

To update the Keycloak version:

1. Update `keycloak_image` variable in `keycloak.tfvars`:

   ```hcl
   keycloak_image = "quay.io/keycloak/keycloak:24.0.5"
   ```

2. Apply the changes:

   ```bash
   terraform plan -var-file=keycloak.tfvars
   terraform apply -var-file=keycloak.tfvars
   ```

ECS will perform a rolling deployment with zero downtime.

## Disaster Recovery

### Task Failure

Failed ECS tasks are automatically replaced by the ECS service (health checks trigger replacement).

### Database Failure

With Multi-AZ enabled (default in production):

- Automatic failover to standby instance in another AZ
- Typically completes within 60-120 seconds

### Complete Failure

```bash
# Restore from snapshot
aws rds restore-db-instance-from-db-snapshot \
  --db-instance-identifier prod-keycloak-db-restored \
  --db-snapshot-identifier prod-keycloak-db-backup-xxxxx

# Update task definition with new RDS endpoint
# Redeploy ECS service
```

## Cost Optimization

For production environments:

- Use appropriate instance classes (db.t3.small minimum)
- Enable auto-scaling to handle variable load
- Consider Reserved Instances for baseline load
- Monitor CloudWatch metrics to optimize resource allocation
- Use Fargate Spot for non-critical workloads (not recommended for prod database)

## Important Notes

- **Deletion Protection**: ALB has deletion protection enabled
- **Final Snapshots**: Database always creates final snapshot before deletion
- **Secret Recovery**: 30-day recovery window for deleted secrets
- **Health Checks**: Tasks must pass health checks to be considered healthy
- **Rolling Updates**: ECS performs rolling updates for zero-downtime deployments
- **Log Retention**: Logs retained for 30 days in production
- **Backup Retention**: Database backups retained for 30 days
- **Multi-AZ**: Always enabled for production RDS

## Troubleshooting

### Tasks not becoming healthy

Check ECS logs:

```bash
aws logs tail /ecs/prod-keycloak --follow
```

Verify health check endpoint:

```bash
curl https://<alb-dns>/health/ready
```

Verify ALB security group allows traffic on port 443.

### Database connection errors

Verify:

- Security group rules allow ECS to RDS traffic
- RDS endpoint is correct in task definition logs
- Database credentials in Secrets Manager are correct

### Slow response times

Check:

- RDS CPU and memory metrics in CloudWatch
- ECS task CPU and memory utilization
- Network latency between AZs
- Consider increasing db_instance_class or ecs_cpu

## Additional Resources

- [Keycloak Official Documentation](https://www.keycloak.org/)
- [Keycloak High Availability](https://www.keycloak.org/high-availability/introduction)
- [AWS ECS Best Practices](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/best_practices.html)
- [RDS PostgreSQL Guide](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/USER_PostgreSQL.html)
- [AWS Secrets Manager](https://docs.aws.amazon.com/secretsmanager/)

## Terraform Technical Reference

### Providers

| Name | Version |
| ---- | ------- |
| aws  | ~> 6.0  |

### Resources

| Name                                                                                                                                                                    | Type        |
| ----------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------- |
| [aws_appautoscaling_policy.ecs_policy_cpu](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/appautoscaling_policy)                           | resource    |
| [aws_appautoscaling_policy.ecs_policy_memory](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/appautoscaling_policy)                        | resource    |
| [aws_appautoscaling_target.ecs_target](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/appautoscaling_target)                               | resource    |
| [aws_cloudwatch_log_group.ecs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_log_group)                                        | resource    |
| [aws_db_instance.keycloak](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/db_instance)                                                     | resource    |
| [aws_db_subnet_group.keycloak](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/db_subnet_group)                                             | resource    |
| [aws_ecs_cluster.keycloak](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_cluster)                                                     | resource    |
| [aws_ecs_cluster_capacity_providers.keycloak](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_cluster_capacity_providers)               | resource    |
| [aws_ecs_service.keycloak](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_service)                                                     | resource    |
| [aws_ecs_task_definition.keycloak](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_task_definition)                                     | resource    |
| [aws_iam_role.ecs_task_execution_role](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role)                                            | resource    |
| [aws_iam_role_policy.ecs_task_execution_secrets](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy)                           | resource    |
| [aws_iam_role_policy_attachment.ecs_task_execution_role_policy](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment) | resource    |
| [aws_lb.keycloak](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb)                                                                       | resource    |
| [aws_lb_listener.keycloak_http_redirect](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_listener)                                       | resource    |
| [aws_lb_listener.keycloak_https](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_listener)                                               | resource    |
| [aws_lb_target_group.keycloak](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_target_group)                                             | resource    |
| [aws_secretsmanager_secret.admin_password](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/secretsmanager_secret)                           | resource    |
| [aws_secretsmanager_secret.db_password](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/secretsmanager_secret)                              | resource    |
| [aws_secretsmanager_secret_version.admin_password](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/secretsmanager_secret_version)           | resource    |
| [aws_secretsmanager_secret_version.db_password](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/secretsmanager_secret_version)              | resource    |
| [aws_security_group.alb](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group)                                                    | resource    |
| [aws_security_group.ecs_tasks](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group)                                              | resource    |
| [aws_security_group.rds](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group)                                                    | resource    |
| [aws_subnets.keycloak](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/subnets)                                                          | data source |
| [aws_vpc.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/vpc)                                                                      | data source |

### Inputs

| Name                         | Description                                                                                                                      | Type           | Default                              | Required |
| ---------------------------- | -------------------------------------------------------------------------------------------------------------------------------- | -------------- | ------------------------------------ | :------: |
| acm_certificate_arn          | ARN of the ACM certificate for HTTPS. If not provided, only HTTP will be available (not recommended for production)              | `string`       | `""`                                 |    no    |
| autoscaling_cpu_threshold    | CPU utilization threshold for auto-scaling                                                                                       | `number`       | `70.0`                               |    no    |
| autoscaling_memory_threshold | Memory utilization threshold for auto-scaling                                                                                    | `number`       | `80.0`                               |    no    |
| availability_zones           | List of availability zones for RDS and ECS deployment                                                                            | `list(string)` | `["us-east-1a", "us-east-1b"]`       |    no    |
| aws_account_id               | AWS Account ID                                                                                                                   | `string`       | n/a                                  |   yes    |
| aws_profile                  | AWS CLI profile to use                                                                                                           | `string`       | `"default"`                          |    no    |
| aws_region                   | AWS region for resources                                                                                                         | `string`       | n/a                                  |   yes    |
| db_allocated_storage         | Allocated storage for RDS in GB                                                                                                  | `number`       | `100`                                |    no    |
| db_backup_retention_days     | Number of days to retain backups                                                                                                 | `number`       | `30`                                 |    no    |
| db_engine_version            | PostgreSQL engine version                                                                                                        | `string`       | `"16.1"`                             |    no    |
| db_instance_class            | RDS instance type                                                                                                                | `string`       | `"db.t3.small"`                      |    no    |
| db_iops                      | IOPS for gp3 storage                                                                                                             | `number`       | `3000`                               |    no    |
| db_multi_az                  | Enable Multi-AZ deployment for RDS                                                                                               | `bool`         | `true`                               |    no    |
| db_name                      | Database name for Keycloak                                                                                                       | `string`       | `"keycloak"`                         |    no    |
| db_password                  | Master password for RDS database                                                                                                 | `string`       | n/a                                  |   yes    |
| db_username                  | Master username for RDS database                                                                                                 | `string`       | `"keycloak_admin"`                   |    no    |
| ecs_cpu                      | CPU units for ECS task (256, 512, 1024, 2048, 4096)                                                                              | `number`       | `1024`                               |    no    |
| ecs_desired_count            | Desired number of ECS tasks                                                                                                      | `number`       | `3`                                  |    no    |
| ecs_max_capacity             | Maximum number of ECS tasks for auto-scaling                                                                                     | `number`       | `6`                                  |    no    |
| ecs_memory                   | Memory in MB for ECS task                                                                                                        | `number`       | `2048`                               |    no    |
| environment                  | Environment name (dev or prod)                                                                                                   | `string`       | n/a                                  |   yes    |
| keycloak_admin_password      | Keycloak admin password                                                                                                          | `string`       | n/a                                  |   yes    |
| keycloak_admin_user          | Keycloak admin username                                                                                                          | `string`       | `"admin"`                            |    no    |
| keycloak_hostname            | Keycloak hostname (should be ALB DNS or custom domain)                                                                           | `string`       | n/a                                  |   yes    |
| keycloak_image               | Keycloak Docker image URI (do not use the 'latest' tag in production; specify a version, e.g., quay.io/keycloak/keycloak:24.0.1) | `string`       | `"quay.io/keycloak/keycloak:24.0.1"` |    no    |
| log_retention_days           | CloudWatch log retention in days                                                                                                 | `number`       | `30`                                 |    no    |
| vpc_id                       | VPC ID for Keycloak resources                                                                                                    | `string`       | n/a                                  |   yes    |

### Outputs

| Name                      | Description                                                      |
| ------------------------- | ---------------------------------------------------------------- |
| admin_password_secret_arn | ARN of the admin password secret in Secrets Manager              |
| alb_arn                   | ARN of the Application Load Balancer                             |
| alb_dns_name              | DNS name of the Application Load Balancer                        |
| alb_target_group_arn      | ARN of the ALB target group                                      |
| alb_zone_id               | Zone ID of the Application Load Balancer                         |
| cloudwatch_log_group      | CloudWatch log group name for ECS logs                           |
| db_password_secret_arn    | ARN of the database password secret in Secrets Manager           |
| ecs_cluster_name          | Name of the ECS cluster                                          |
| ecs_service_name          | Name of the ECS service                                          |
| keycloak_url              | URL to access Keycloak (uses HTTPS if certificate is configured) |
| rds_address               | RDS database address (without port)                              |
| rds_endpoint              | RDS database endpoint                                            |
| rds_identifier            | RDS database identifier                                          |
| rds_port                  | RDS database port                                                |
| vpc_id                    | ID of the VPC                                                    |
