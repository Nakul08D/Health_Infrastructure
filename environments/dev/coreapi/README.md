# CoreAPI Infrastructure (dev)

This stack deploys CoreAPI resources (ECS, ALB, ECR, IAM) in dev.
It expects shared networking (NAT + private subnets) from `../shared`.

## Networking

- ALB should remain in public subnets.
- ECS tasks/services should target private subnets to egress via NAT.
- Provide `subnet_ids` for services and `alb_subnet_ids` for the load balancer.

## Key Variables

- `aws_region`, `environment`
- `vpc_id`
- `subnet_ids` (use shared `private_subnet_ids`)
- `alb_subnet_ids` (public subnets)
- `security_group_ids`
- App-specific settings (task family, image, ports, secrets, etc.)

## Usage

```zsh
cd environments/dev/coreapi
terraform init
terraform plan -var-file=coreapi.tfvars
terraform apply -var-file=coreapi.tfvars
```

## Migrating to NAT egress

- Ensure tasks do not assign public IPs.
- Switch `subnet_ids` to shared private subnets.
- Verify SG egress and DNS resolution for external services.

## Terraform Technical Reference

### Providers

| Name | Version |
| ---- | ------- |
| aws  | ~> 6.0  |

### Resources

| Name                                                                                                                                                               | Type        |
| ------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ----------- |
| [aws_cloudwatch_log_group.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_log_group)                                  | resource    |
| [aws_ecr_repository.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecr_repository)                                              | resource    |
| [aws_ecs_cluster.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_cluster)                                                    | resource    |
| [aws_ecs_service.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_service)                                                    | resource    |
| [aws_ecs_task_definition.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_task_definition)                                    | resource    |
| [aws_iam_policy_document.ecs_task_assume_role](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document)                 | data source |
| [aws_iam_policy_document.ecs_task_execution_secrets](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document)           | data source |
| [aws_iam_policy_document.ecs_task_role_inline](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document)                 | data source |
| [aws_iam_role.ecs_task_execution_role](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_role)                                    | data source |
| [aws_lb.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb)                                                                      | resource    |
| [aws_lb_listener.http](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_listener)                                                    | resource    |
| [aws_lb_listener.https](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_listener)                                                   | resource    |
| [aws_lb_target_group.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_target_group)                                            | resource    |
| [aws_secretsmanager_secret.database](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/secretsmanager_secret)                         | data source |
| [aws_secretsmanager_secret.keycloak](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/secretsmanager_secret)                         | data source |
| [aws_secretsmanager_secret_version.database_current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/secretsmanager_secret_version) | data source |
| [aws_secretsmanager_secret_version.keycloak_current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/secretsmanager_secret_version) | data source |
| [aws_security_group.alb](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group)                                               | resource    |
| [aws_subnets.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/subnets)                                                         | data source |
| [aws_vpc.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/vpc)                                                                 | data source |

### Inputs

| Name                              | Description                                                             | Type           | Default                                                                                 | Required |
| --------------------------------- | ----------------------------------------------------------------------- | -------------- | --------------------------------------------------------------------------------------- | :------: |
| alb_name                          | Name of the Application Load Balancer                                   | `string`       | `"Updated-coreapi-dev"`                                                                 |    no    |
| alb_security_group_name           | Name of the ALB security group                                          | `string`       | `"Alb-SG"`                                                                              |    no    |
| alb_subnet_ids                    | List of subnet IDs for the load balancer                                | `list(string)` | `[`                                                                                     |    no    |
| api_host                          | API host for CoreAPI                                                    | `string`       | `"0.0.0.0"`                                                                             |    no    |
| api_port                          | API port for CoreAPI                                                    | `number`       | `8000`                                                                                  |    no    |
| aws_account_id                    | AWS Account ID                                                          | `string`       | n/a                                                                                     |   yes    |
| aws_region                        | AWS region for resources                                                | `string`       | n/a                                                                                     |   yes    |
| cms_base_url                      | CMS base URL                                                            | `string`       | n/a                                                                                     |   yes    |
| cms_secret_name                   | CMS secret name                                                         | `string`       | n/a                                                                                     |   yes    |
| container_env                     | Container environment (Development, Production, etc.)                   | `string`       | `"Development"`                                                                         |    no    |
| container_name                    | Name of the container in the task definition                            | `string`       | `"updatedcoreapi"`                                                                      |    no    |
| container_port                    | Port exposed by the container                                           | `number`       | `8000`                                                                                  |    no    |
| cors_allowed_origins              | CORS allowed origins for CoreAPI                                        | `list(string)` | n/a                                                                                     |   yes    |
| database_secret_name              | AWS Secrets Manager secret name containing the database URL for CoreAPI | `string`       | `"coreapi-dev-db"`                                                                      |    no    |
| debug                             | Debug mode for CoreAPI                                                  | `string`       | `"false"`                                                                               |    no    |
| docker_image_tag                  | Docker image tag to deploy                                              | `string`       | `"latest"`                                                                              |    no    |
| ecr_image_tag_mutability          | Tag mutability setting for the ECR repository                           | `string`       | `"MUTABLE"`                                                                             |    no    |
| ecr_repository_name               | Name of the ECR repository                                              | `string`       | n/a                                                                                     |   yes    |
| ecr_scan_on_push                  | Enable image scanning on push                                           | `bool`         | `true`                                                                                  |    no    |
| ecs_cluster_name                  | Name of the ECS cluster                                                 | `string`       | n/a                                                                                     |   yes    |
| ecs_desired_count                 | Desired number of tasks                                                 | `number`       | `1`                                                                                     |    no    |
| ecs_service_name                  | Name of the ECS service                                                 | `string`       | n/a                                                                                     |   yes    |
| ecs_task_cpu                      | CPU units for the ECS task                                              | `string`       | `"256"`                                                                                 |    no    |
| ecs_task_family                   | Family name for the ECS task definition                                 | `string`       | n/a                                                                                     |   yes    |
| ecs_task_memory                   | Memory for the ECS task                                                 | `string`       | `"512"`                                                                                 |    no    |
| environment                       | Environment name (dev or prod)                                          | `string`       | n/a                                                                                     |   yes    |
| etl_batch_size                    | ETL batch size for CoreAPI                                              | `number`       | `5000`                                                                                  |    no    |
| etl_data_path                     | ETL data path for CoreAPI                                               | `string`       | `"./data"`                                                                              |    no    |
| etl_log_level                     | ETL log level for CoreAPI                                               | `string`       | `"DEBUG"`                                                                               |    no    |
| health_check_grace_period_seconds | Health check grace period in seconds for ECS service                    | `number`       | `150`                                                                                   |    no    |
| health_check_interval             | Health check interval in seconds                                        | `number`       | `30`                                                                                    |    no    |
| health_check_path                 | Path for container health check endpoint                                | `string`       | `"/health"`                                                                             |    no    |
| health_check_retries              | Number of health check retries                                          | `number`       | `3`                                                                                     |    no    |
| health_check_start_period         | Health check start period in seconds                                    | `number`       | `60`                                                                                    |    no    |
| health_check_timeout              | Health check timeout in seconds                                         | `number`       | `5`                                                                                     |    no    |
| keycloak_client_id                | Keycloak client ID                                                      | `string`       | n/a                                                                                     |   yes    |
| keycloak_realm                    | Keycloak realm                                                          | `string`       | n/a                                                                                     |   yes    |
| keycloak_secret_name              | AWS Secrets Manager secret name containing the Keycloak client secret   | `string`       | n/a                                                                                     |   yes    |
| keycloak_url                      | Keycloak URL                                                            | `string`       | n/a                                                                                     |   yes    |
| log_level                         | Log level for CoreAPI                                                   | `string`       | `"DEBUG"`                                                                               |    no    |
| log_retention_days                | CloudWatch logs retention in days                                       | `number`       | `7`                                                                                     |    no    |
| security_group_ids                | Security group IDs for ECS service                                      | `list(string)` | `[]`                                                                                    |    no    |
| ssl_certificate_arn               | ARN of the SSL certificate for HTTPS listener                           | `string`       | `"arn:aws:acm:us-east-2:529088256236:certificate/3a5d00b0-6f0e-4a69-af20-5ff5b5ca9f1e"` |    no    |
| subnet_ids                        | Subnet IDs for ECS service                                              | `list(string)` | `[]`                                                                                    |    no    |
| target_group_name                 | Name of the target group                                                | `string`       | `"updated-coreapi-TG"`                                                                  |    no    |
| task_execution_role_name          | Name for the ECS task execution role                                    | `string`       | `"ecsTaskExecutionRole"`                                                                |    no    |
| task_role_name                    | Name for the ECS task role                                              | `string`       | `"ecsTaskRole"`                                                                         |    no    |
| vpc_id                            | VPC ID for ECS deployment                                               | `string`       | `"vpc-00c06bd76378f5310"`                                                               |    no    |

### Outputs

| Name                    | Description                               |
| ----------------------- | ----------------------------------------- |
| alb_arn                 | ARN of the Application Load Balancer      |
| alb_dns_name            | DNS name of the Application Load Balancer |
| alb_security_group_id   | ID of the ALB security group              |
| alb_zone_id             | Zone ID of the Application Load Balancer  |
| ecr_repository_arn      | ARN of the ECR repository                 |
| ecr_repository_url      | URL of the ECR repository                 |
| ecs_cluster_arn         | ARN of the ECS cluster                    |
| ecs_cluster_id          | ID of the ECS cluster                     |
| ecs_service_id          | ID of the ECS service                     |
| ecs_service_name        | Name of the ECS service                   |
| ecs_task_definition_arn | ARN of the ECS task definition            |
| log_group_name          | Name of the CloudWatch log group          |
| target_group_arn        | ARN of the target group                   |
| task_execution_role_arn | ARN of the ECS task execution role        |
| task_role_arn           | ARN of the ECS task role                  |
