# Directory Web Infrastructure (dev)

This stack deploys the directory-web app resources in dev (ECS/ALB).
It should use shared networking from `../shared` for consistent egress.

## Networking

- ALB in public subnets for internet ingress.
- Service tasks in private subnets to egress via NAT.

## Key Variables

- `aws_region`, `environment`
- `vpc_id`
- `subnet_ids` (use shared `private_subnet_ids`)
- `alb_subnet_ids` (public subnets)
- `security_group_ids`

## Usage

```zsh
cd environments/dev/directory-web
terraform init
terraform plan -var-file=directory-web.tfvars
terraform apply -var-file=directory-web.tfvars
```

## Migration tips

- Remove public IP assignment on tasks.
- Ensure SG egress allows required destinations.
- Confirm DNS and ALB listeners/target groups remain unchanged.

## Terraform Technical Reference

### Providers

| Name | Version |
| ---- | ------- |
| aws  | ~> 6.0  |

### Resources

| Name                                                                                                                                  | Type        |
| ------------------------------------------------------------------------------------------------------------------------------------- | ----------- |
| [aws_cloudwatch_log_group.ecs_logs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_log_group) | resource    |
| [aws_ecr_repository.directory_web](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/ecr_repository)     | data source |
| [aws_ecs_cluster.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_cluster)                       | resource    |
| [aws_ecs_service.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_service)                       | resource    |
| [aws_ecs_task_definition.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_task_definition)       | resource    |
| [aws_iam_role.ecs_task_execution_role](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_role)       | data source |
| [aws_lb.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb)                                         | resource    |
| [aws_lb_listener.http](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_listener)                       | resource    |
| [aws_lb_listener.https](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_listener)                      | resource    |
| [aws_lb_target_group.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_target_group)               | resource    |
| [aws_security_group.alb](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group)                  | resource    |
| [aws_subnets.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/subnets)                            | data source |
| [aws_vpc.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/vpc)                                    | data source |

### Inputs

| Name                       | Description                                   | Type           | Default                                                                                 | Required |
| -------------------------- | --------------------------------------------- | -------------- | --------------------------------------------------------------------------------------- | :------: |
| alb_name                   | Name of the Application Load Balancer         | `string`       | `"Directory-web-dev"`                                                                   |    no    |
| alb_security_group_name    | Name of the ALB security group                | `string`       | `"directory-web-alb"`                                                                   |    no    |
| aws_region                 | AWS region for resources                      | `string`       | `"us-east-2"`                                                                           |    no    |
| cluster_name               | Name of the ECS cluster                       | `string`       | `"directory-web-dev"`                                                                   |    no    |
| container_memory           | Memory for the container in MB                | `number`       | `1024`                                                                                  |    no    |
| container_name             | Name of the container                         | `string`       | `"directory-web"`                                                                       |    no    |
| container_port             | Port exposed by the container                 | `number`       | `80`                                                                                    |    no    |
| desired_count              | Desired number of tasks                       | `number`       | `1`                                                                                     |    no    |
| ecr_image_tag              | Tag of the ECR image to deploy                | `string`       | `"latest"`                                                                              |    no    |
| ecr_repository_name        | Name of the ECR repository                    | `string`       | `"directory-web-dev"`                                                                   |    no    |
| environment                | Environment name (dev or prod)                | `string`       | `"dev"`                                                                                 |    no    |
| execution_role_arn         | ARN of the IAM role for ECS task execution    | `string`       | `"arn:aws:iam::529088256236:role/ecsTaskExecutionRole"`                                 |    no    |
| health_check_grace_period  | Health check grace period in seconds          | `number`       | `120`                                                                                   |    no    |
| service_name               | Name of the ECS service                       | `string`       | `"directory-web-service"`                                                               |    no    |
| ssl_certificate_arn        | ARN of the SSL certificate for HTTPS listener | `string`       | `"arn:aws:acm:us-east-2:529088256236:certificate/3a5d00b0-6f0e-4a69-af20-5ff5b5ca9f1e"` |    no    |
| subnet_ids                 | List of subnet IDs for the load balancer      | `list(string)` | `[`                                                                                     |    no    |
| target_group_name          | Name of the target group                      | `string`       | `"directory-web-tg"`                                                                    |    no    |
| task_cpu                   | CPU units for the task                        | `string`       | `"512"`                                                                                 |    no    |
| task_family                | Family name for the ECS task definition       | `string`       | `"directory-web-dev"`                                                                   |    no    |
| task_memory                | Memory for the task in MB                     | `string`       | `"1024"`                                                                                |    no    |
| task_role_arn              | ARN of the IAM role for the ECS task          | `string`       | `"arn:aws:iam::529088256236:role/ecsTaskExecutionRole"`                                 |    no    |
| vite_coreapi_base_url      | Base URL for Core API                         | `string`       | `"https://dev-api.healthy-ms.com"`                                                      |    no    |
| vite_encryption_key        | Encryption key for Vite                       | `string`       | `"local-key"`                                                                           |    no    |
| vite_keycloak_client_id    | Keycloak client ID                            | `string`       | `"React frontend"`                                                                      |    no    |
| vite_keycloak_realm        | Keycloak realm                                | `string`       | `"master"`                                                                              |    no    |
| vite_keycloak_redirect_uri | Keycloak redirect URI                         | `string`       | `"https://dev-directory.healthy-ms.com/"`                                               |    no    |
| vite_keycloak_url          | Keycloak URL                                  | `string`       | `"https://keymaster-dev.qualexahealthcare.com"`                                         |    no    |
| vpc_id                     | ID of the VPC                                 | `string`       | `"vpc-00c06bd76378f5310"`                                                               |    no    |

### Outputs

| Name                     | Description                               |
| ------------------------ | ----------------------------------------- |
| alb_arn                  | ARN of the Application Load Balancer      |
| alb_dns_name             | DNS name of the Application Load Balancer |
| alb_zone_id              | Zone ID of the Application Load Balancer  |
| cloudwatch_log_group     | Name of the CloudWatch log group          |
| cluster_arn              | ARN of the ECS cluster                    |
| cluster_id               | ID of the ECS cluster                     |
| ecr_repository_url       | URL of the ECR repository                 |
| security_group_id        | ID of the ALB security group              |
| service_id               | ID of the ECS service                     |
| service_name             | Name of the ECS service                   |
| target_group_arn         | ARN of the target group                   |
| task_definition_arn      | ARN of the task definition                |
| task_definition_revision | Revision of the task definition           |
