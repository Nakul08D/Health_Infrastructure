# CoreAPI Infrastructure (qa)

This stack deploys CoreAPI resources (ECS, ALB, ECR, IAM) in the QA/Staging environment.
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
cd environments/qa/coreapi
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
