# data-pipelines-python (dev)

This folder manages Terraform state for the existing `data-pipelines-python` ECS workload in `dev`. The goal is to import the currently running AWS resources (ECR repo, ECS cluster, task definition, service, ALB, target group, listeners, log group, IAM roles) so they become Terraform-managed.

## Files

- `backend.tf` – Remote state backend (S3). Update bucket if needed.
- `providers.tf` – AWS provider + default tags.
- `variables.tf` – All configurable inputs (names default to dev values – adjust before import).
- `main.tf` – Resource definitions matching existing infra (will be imported).
- `outputs.tf` – Useful outputs after apply.
- `data-pipelines-python.tfvars.example` – Example variable file.
- `import_all.sh` – Helper script to perform imports using AWS CLI discovery.

## Workflow

1. Copy `data-pipelines-python.tfvars.example` to `data-pipelines-python.tfvars` and adjust values to match live AWS names (especially cluster, service, repo, roles, ALB names, target group).
2. Export/load AWS credentials (`helpers/load-aws-creds.sh` if available) and ensure CLI works (`aws sts get-caller-identity`).
3. Initialize Terraform:

   ```bash
   terraform init -backend-config="bucket=YOUR_BUCKET" -backend-config="region=us-east-2"
   ```

4. (Optional) Run individual discovery commands to confirm resources.
5. Run imports via script:

   ```bash
   ./import_all.sh
   ```

6. After imports, run:

   ```bash
   terraform plan -var-file=data-pipelines-python.tfvars
   ```

   Resolve any drift by editing `main.tf` until plan shows no changes (or only intentional ones).

7. Commit state & code.

## Import Command Reference

See `import_all.sh` for automated version. Key patterns:

- ECR: `terraform import aws_ecr_repository.main <repository_name>`
- Log Group: `terraform import aws_cloudwatch_log_group.main /ecs/<task_family>`
- IAM Execution Role: `terraform import aws_iam_role.ecs_task_execution_role <role_name>`
- IAM Task Role: `terraform import aws_iam_role.ecs_task_role <role_name>`
- IAM Policy Attach: `terraform import aws_iam_role_policy_attachment.ecs_task_execution_role_policy <role_name>/arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy`
- Inline Policies: `terraform import aws_iam_role_policy.ecs_task_execution_secrets_policy <role_name>:<policy_name>`
- ECS Cluster: `terraform import aws_ecs_cluster.main <cluster_arn>`
- Task Definition: `terraform import aws_ecs_task_definition.main <task_definition_arn>`
- ECS Service: `terraform import aws_ecs_service.main <cluster_name>/<service_name>`
- ALB: `terraform import aws_lb.main <alb_arn>`
- Target Group: `terraform import aws_lb_target_group.main <tg_arn>`
- Listener (HTTP only): `terraform import aws_lb_listener.http <listener_arn>`
- Security Group: `terraform import aws_security_group.alb <sg_id>`

## Post-Import Adjustments

- Confirm health check settings in target group match actual.
- Ensure container definitions (env vars & secrets) reflect real running task definition JSON (`aws ecs describe-task-definition`).
- If roles are shared, consider referencing them via data sources instead of managing as resources.

## Converting Managed Roles to Data Sources (Optional)

Replace `aws_iam_role` resources with:

```hcl
data "aws_iam_role" "ecs_task_execution_role" { name = var.task_execution_role_name }
```

And remove their resource blocks & related policies if not to be managed.

## Safety Notes

- Do not apply before all imports are complete; otherwise Terraform may try to create duplicates.
- Keep the imported state consistent with code to avoid accidental replacement.

## Terraform Technical Reference

### Providers

| Name | Version |
| ---- | ------- |
| aws  | ~> 6.0  |

### Resources

| Name                                                                                                                                 | Type        |
| ------------------------------------------------------------------------------------------------------------------------------------ | ----------- |
| [aws_cloudwatch_log_group.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_log_group)    | resource    |
| [aws_ecr_repository.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecr_repository)                | resource    |
| [aws_ecs_cluster.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/ecs_cluster)                   | data source |
| [aws_ecs_service.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_service)                      | resource    |
| [aws_ecs_task_definition.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_task_definition)      | resource    |
| [aws_iam_role.ecs_task_execution_role](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_role)      | data source |
| [aws_lb.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb)                                        | resource    |
| [aws_lb_listener.http](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_listener)                      | resource    |
| [aws_lb_target_group.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_target_group)              | resource    |
| [aws_secretsmanager_secret.dp](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/secretsmanager_secret) | data source |
| [aws_security_group.alb](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group)                 | resource    |
| [aws_subnets.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/subnets)                           | data source |
| [aws_vpc.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/vpc)                                   | data source |

### Inputs

| Name                              | Description                                                                  | Type           | Default                                            | Required |
| --------------------------------- | ---------------------------------------------------------------------------- | -------------- | -------------------------------------------------- | :------: |
| alb_name                          | ALB name                                                                     | `string`       | `"data-pipelines-python-alb"`                      |    no    |
| alb_security_group_id             | Existing ALB security group ID (use to avoid recreation)                     | `string`       | `"sg-03f2d87f9d95aff58"`                           |    no    |
| alb_security_group_name           | ALB security group name                                                      | `string`       | `"data-pipelines-python-alb-sg"`                   |    no    |
| alb_subnet_ids                    | Subnets for ALB                                                              | `list(string)` | `[`                                                |    no    |
| aws_region                        | AWS region for resources                                                     | `string`       | `"us-east-2"`                                      |    no    |
| container_name                    | Container name inside task definition                                        | `string`       | `"data-pipelines-python"`                          |    no    |
| container_port                    | Exposed container port                                                       | `number`       | `8000`                                             |    no    |
| docker_image_tag                  | Docker image tag to deploy                                                   | `string`       | `"latest"`                                         |    no    |
| ecr_image_tag_mutability          | Tag mutability setting                                                       | `string`       | `"MUTABLE"`                                        |    no    |
| ecr_repository_name               | Existing ECR repository name                                                 | `string`       | `"data-pipelines-python-dev"`                      |    no    |
| ecr_scan_on_push                  | Enable image scanning                                                        | `bool`         | `true`                                             |    no    |
| ecs_cluster_name                  | Name of the ECS cluster (existing)                                           | `string`       | `"data-pipelines-python-dev"`                      |    no    |
| ecs_desired_count                 | Desired number of tasks                                                      | `number`       | `2`                                                |    no    |
| ecs_service_name                  | Name of the ECS service (existing)                                           | `string`       | `"data-pipelines-python-service"`                  |    no    |
| ecs_task_cpu                      | CPU units for the task                                                       | `string`       | `"512"`                                            |    no    |
| ecs_task_family                   | Task definition family name                                                  | `string`       | `"data-pipelines-python-dev"`                      |    no    |
| ecs_task_memory                   | Memory for the task (MB)                                                     | `string`       | `"1024"`                                           |    no    |
| environment                       | Environment name (dev or prod)                                               | `string`       | `"dev"`                                            |    no    |
| extra_environment                 | Additional environment variables for container (list of objects: name/value) | `list(object(` | `[]`                                               |    no    |
| health_check_grace_period_seconds | Grace period before service health checks                                    | `number`       | `120`                                              |    no    |
| health_check_path                 | Path used for container health check                                         | `string`       | `"/health"`                                        |    no    |
| log_retention_days                | CloudWatch log retention                                                     | `number`       | `7`                                                |    no    |
| secret_keys                       | List of secret keys to inject into the container                             | `list(string)` | `[`                                                |    no    |
| secrets_manager_secret_name       | AWS Secrets Manager secret name containing app configuration keys            | `string`       | `"data-pipelines-python-dev"`                      |    no    |
| security_group_ids                | Additional security groups for service ENIs (if any)                         | `list(string)` | `[]`                                               |    no    |
| target_group_name                 | Target group name                                                            | `string`       | `"data-pipelines-python-tg"`                       |    no    |
| task_execution_role_name          | Name of existing ECS task execution role                                     | `string`       | `"ecsTaskExecutionRole"`                           |    no    |
| task_role_name                    | Name of existing ECS task role                                               | `string`       | `"data-pipelines-task-role" # update if different` |    no    |
| vpc_id                            | VPC ID                                                                       | `string`       | `"vpc-00c06bd76378f5310"`                          |    no    |

### Outputs

| Name                    | Description                  |
| ----------------------- | ---------------------------- |
| alb_arn                 | ALB ARN                      |
| alb_security_group_id   | ID of the ALB security group |
| ecr_repository_arn      | ARN of the ECR repository    |
| ecr_repository_url      | URL of the ECR repository    |
| ecs_cluster_arn         | ARN of the ECS cluster       |
| ecs_service_name        | Name of the ECS service      |
| ecs_task_definition_arn | ARN of the task definition   |
| log_group_name          | CloudWatch log group name    |
| target_group_arn        | Target group ARN             |
