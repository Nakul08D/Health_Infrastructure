# Keycloak Infrastructure (dev)

A sustainable, production-ready Keycloak deployment on AWS using modern cloud-native practices.

## Overview

This configuration deploys Keycloak with high availability, scalability, and security best practices:

- **ECS Fargate**: Container-based deployment for automatic scaling and simplified operations
- **RDS PostgreSQL**: Managed database with automated backups and multi-AZ support
- **Application Load Balancer**: Distributes traffic across ECS tasks with health checks
- **Auto Scaling**: Automatic scaling based on CPU and memory utilization
- **Secrets Manager**: Secure storage of database and admin passwords
- **CloudWatch Logs**: Centralized logging for monitoring and debugging
- **Container Insights**: Enhanced ECS monitoring with CloudWatch

## Architecture

```text
Internet
    |
    v
Application Load Balancer (ALB)
    |
    ├── ECS Task 1 (Keycloak)
    ├── ECS Task 2 (Keycloak)
    └── ECS Task N (Auto-scaled)
    |
    v
RDS PostgreSQL Database (Multi-AZ available)
```

### Key Components

1. **ECS Fargate Cluster**: Serverless container orchestration

   - Automatic scaling between 2-4 tasks (configurable)
   - Health checks on Keycloak's `/health/ready` endpoint
   - Container Insights monitoring enabled

2. **RDS PostgreSQL Database**:

   - Automated daily backups (7-day retention by default)
   - Encrypted storage (gp3 volumes)
   - Optional multi-AZ deployment for prod
   - CloudWatch log exports

3. **Application Load Balancer**:

   - HTTP/HTTPS traffic distribution
   - Target group with health checks
   - Cross-zone load balancing

4. **Security**:
   - Isolated security groups for each component
   - Passwords stored in AWS Secrets Manager
   - RDS only accessible from ECS tasks
   - ALB only accepts traffic on ports 80/443

## Prerequisites

Before deploying, ensure you have:

1. AWS credentials configured
2. Terraform installed (>= 1.0)
3. S3 bucket for Terraform state storage
4. DynamoDB table for state locking
5. Existing VPC with subnets in at least 2 availability zones

## Usage

### 1. Copy and configure variables

```bash
cd environments/dev/keycloak
cp keycloak.tfvars.example keycloak.tfvars
```

Edit `keycloak.tfvars` with your values:

```hcl
aws_region              = "us-east-2"
environment             = "dev"
aws_account_id          = "123456789012"
vpc_id                  = "vpc-xxxxx"
availability_zones      = ["us-east-2a", "us-east-2b"]

# Keycloak Configuration
keycloak_hostname       = "keycloak.example.com"
keycloak_admin_password = "SecurePassword123!"

# Database Configuration
db_password             = "DBSecurePassword123!"
db_instance_class       = "db.t3.micro"
db_multi_az             = false

# ECS Configuration
ecs_cpu                 = 512
ecs_memory              = 1024
ecs_desired_count       = 2
ecs_max_capacity        = 4
```

### 2. Initialize Terraform

```bash
terraform init
```

### 3. Plan and Apply

```bash
terraform plan -var-file=keycloak.tfvars
terraform apply -var-file=keycloak.tfvars
```

## Configuration Reference

### RDS Database

- **Engine**: PostgreSQL 16.1 (default; configurable via db_engine_version)
- **Storage**: 20 GB gp3 (configurable)
- **Backup Retention**: 7 days (configurable)
- **Multi-AZ**: Available for production use
- **Encryption**: Enabled by default

### ECS Service

- **Launch Type**: Fargate (serverless)
- **CPU**: 512 (0.25 vCPU) to 4096 (4 vCPU) - configurable
- **Memory**: 1024 MB to 30 GB - configurable
- **Desired Count**: 2 tasks minimum
- **Auto Scaling**: CPU and memory-based scaling

### Auto Scaling Policies

- **CPU Threshold**: 70% (adjustable)
- **Memory Threshold**: 80% (adjustable)
- **Min Tasks**: 2
- **Max Tasks**: 4 (configurable)

## Outputs

After applying, the following outputs are available:

```bash
terraform output

# Key outputs:
keycloak_url              # Direct URL to access Keycloak
alb_dns_name              # ALB DNS name for CNAME configuration
rds_endpoint              # RDS database endpoint
ecs_cluster_name          # ECS cluster name
cloudwatch_log_group      # Log group for ECS logs
```

## Monitoring

### CloudWatch Logs

View Keycloak logs in CloudWatch:

```bash
aws logs tail /ecs/dev-keycloak --follow
```

### Container Insights

ECS Container Insights provides:

- Task-level CPU and memory utilization
- Container performance metrics
- Service-level monitoring
- Automatic anomaly detection

Access via AWS Console: ECS → Clusters → `dev-keycloak-cluster` → Container Insights

### ECS Health Checks

Health checks are performed every 30 seconds:

- **Healthy**: `/health/ready` returns HTTP 200
- **Grace Period**: 60 seconds after task start
- **Unhealthy Threshold**: 2 consecutive failures triggers replacement

## Scaling & Sizing

Based on Keycloak performance benchmarks:

- **Development**: 2 tasks with 512 CPU / 1024 MB memory
- **Production**: 3+ tasks with 1024 CPU / 2048 MB memory (recommended)

CPU allocation per activity:

- 15 password-based logins/sec = 1 vCPU
- 120 refresh token requests/sec = 1 vCPU
- 120 client credential grants/sec = 1 vCPU

Database sizing (per 100 logins/logout/refresh requests/sec):

- Write IOPS: 1400
- vCPU: 0.35-0.7 (larger for lower latency)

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

ECS will perform a rolling deployment with zero downtime due to the load balancer and multiple tasks.

## Backup & Recovery

### Database Backups

- **Automated**: Daily backups to AWS RDS (7-day retention)
- **Manual**: Create snapshots in AWS Console or via AWS CLI
- **Retention**: Configurable via `db_backup_retention_days`

### Restore from Backup

```bash
# List available snapshots
aws rds describe-db-snapshots --db-instance-identifier dev-keycloak-db

# Restore from snapshot (manual process)
# - Create new RDS instance from snapshot
# - Update ECS task definition with new RDS endpoint
# - Redeploy ECS service
```

## SSL/TLS Configuration

By default, the ALB listens on HTTP port 80. To enable HTTPS:

1. Create or import certificate in ACM
2. Add HTTPS listener to ALB
3. Configure Keycloak hostname for production

Example for production setup in README.

## Disaster Recovery

In case of failure:

1. **ECS Task Failure**: Automatically replaced by ECS service
2. **RDS Database Failure**: With multi-AZ enabled, automatic failover occurs
3. **Complete Failure**: Restore from RDS backup and redeploy stack

## Best Practices Implemented

✅ **High Availability**: Multiple ECS tasks across AZs  
✅ **Auto Scaling**: Automatic scaling based on metrics  
✅ **Database**: Managed RDS with automated backups  
✅ **Load Balancing**: ALB with health checks  
✅ **Security**: Secrets Manager, isolated security groups  
✅ **Monitoring**: CloudWatch Logs and Container Insights  
✅ **Infrastructure as Code**: Complete Terraform configuration  
✅ **Immutable Containers**: Fargate for consistency  
✅ **Encrypted Storage**: RDS storage encryption enabled  
✅ **Separated Concerns**: Distinct security groups per tier

## Cost Optimization

For development environments:

- Use `db.t3.micro` or `db.t3.small` for database
- Set `ecs_desired_count = 1` to save on task costs
- Use `db_multi_az = false` in dev (not needed)
- Consider Fargate Spot for non-critical tasks

## Important Notes

- Passwords are stored in AWS Secrets Manager for security
- ECS tasks will be replaced when task definition changes
- Database changes require manual intervention (use RDS snapshots)
- Always test updates in dev before applying to production
- Configure health checks before going to production

## Troubleshooting

### Tasks not becoming healthy

Check ECS logs:

```bash
aws logs tail /ecs/dev-keycloak --follow
```

Verify health check endpoint:

```bash
curl http://<alb-dns>/health/ready
```

### Database connection errors

Verify security group rules and RDS endpoint in task definition logs.

### Database restore

If database is corrupted, restore from snapshot and update task definition.

## Additional Resources

- [Keycloak Official Documentation](https://www.keycloak.org/)
- [Keycloak High Availability](https://www.keycloak.org/high-availability/introduction)
- [AWS ECS Best Practices](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/best_practices.html)
- [RDS PostgreSQL Guide](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/USER_PostgreSQL.html)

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
| [aws_lb_listener.keycloak_http_forward](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_listener)                                        | resource    |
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
| [aws_subnets.by_az](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/subnets)                                                             | data source |
| [aws_subnets.keycloak](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/subnets)                                                          | data source |
| [aws_vpc.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/vpc)                                                                      | data source |

### Inputs

| Name                         | Description                                                                                                                                                 | Type           | Default                              | Required |
| ---------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------- | ------------------------------------ | :------: |
| acm_certificate_arn          | ARN of the ACM certificate for HTTPS. If not provided, only HTTP will be available (not recommended for production)                                         | `string`       | `""`                                 |    no    |
| autoscaling_cpu_threshold    | CPU utilization threshold for auto-scaling                                                                                                                  | `number`       | `70.0`                               |    no    |
| autoscaling_memory_threshold | Memory utilization threshold for auto-scaling                                                                                                               | `number`       | `80.0`                               |    no    |
| availability_zones           | List of availability zones for RDS and ECS deployment                                                                                                       | `list(string)` | `["us-east-2a", "us-east-2b"]`       |    no    |
| aws_account_id               | AWS Account ID                                                                                                                                              | `string`       | n/a                                  |   yes    |
| aws_profile                  | AWS CLI profile to use                                                                                                                                      | `string`       | `"default"`                          |    no    |
| aws_region                   | AWS region for resources                                                                                                                                    | `string`       | n/a                                  |   yes    |
| db_allocated_storage         | Allocated storage for RDS in GB                                                                                                                             | `number`       | `20`                                 |    no    |
| db_backup_retention_days     | Number of days to retain backups                                                                                                                            | `number`       | `7`                                  |    no    |
| db_engine_version            | PostgreSQL engine version                                                                                                                                   | `string`       | `"16.1"`                             |    no    |
| db_instance_class            | RDS instance type                                                                                                                                           | `string`       | `"db.t3.micro"`                      |    no    |
| db_iops                      | IOPS for gp3 storage. Set to null to use default baseline. Custom IOPS requires >= 400 GB storage. Note: db.t3.micro may not deliver full IOPS performance. | `number`       | `null`                               |    no    |
| db_multi_az                  | Enable Multi-AZ deployment for RDS                                                                                                                          | `bool`         | `false`                              |    no    |
| db_name                      | Database name for Keycloak                                                                                                                                  | `string`       | `"keycloak"`                         |    no    |
| db_password                  | Master password for RDS database                                                                                                                            | `string`       | n/a                                  |   yes    |
| db_username                  | Master username for RDS database                                                                                                                            | `string`       | `"keycloak_admin"`                   |    no    |
| ecs_assign_public_ip         | Assign public IPs to ECS tasks (set true when running in public subnets without NAT)                                                                        | `bool`         | `false`                              |    no    |
| ecs_cpu                      | CPU units for ECS task (256, 512, 1024, 2048, 4096)                                                                                                         | `number`       | `512`                                |    no    |
| ecs_desired_count            | Desired number of ECS tasks                                                                                                                                 | `number`       | `2`                                  |    no    |
| ecs_max_capacity             | Maximum number of ECS tasks for auto-scaling                                                                                                                | `number`       | `4`                                  |    no    |
| ecs_memory                   | Memory in MB for ECS task                                                                                                                                   | `number`       | `1024`                               |    no    |
| environment                  | Environment name (dev or prod)                                                                                                                              | `string`       | n/a                                  |   yes    |
| keycloak_admin_password      | Keycloak admin password                                                                                                                                     | `string`       | n/a                                  |   yes    |
| keycloak_admin_user          | Keycloak admin username                                                                                                                                     | `string`       | `"admin"`                            |    no    |
| keycloak_hostname            | Keycloak hostname (should be ALB DNS or custom domain)                                                                                                      | `string`       | n/a                                  |   yes    |
| keycloak_image               | Keycloak Docker image URI                                                                                                                                   | `string`       | `"quay.io/keycloak/keycloak:24.0.1"` |    no    |
| log_retention_days           | CloudWatch log retention in days                                                                                                                            | `number`       | `7`                                  |    no    |
| vpc_id                       | VPC ID for Keycloak resources                                                                                                                               | `string`       | n/a                                  |   yes    |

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
