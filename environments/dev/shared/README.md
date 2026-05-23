# Shared Infrastructure (dev)

This folder provisions shared networking for dev:

## Remote State Backend

Terraform state is stored remotely in S3 with DynamoDB locking.

- Bucket: `terraform-state-bucket-dev1925`
- Region: `us-east-2`
- DynamoDB table for locks: `terraform-locks-dev`
- State keys per component, e.g. `shared/terraform.tfstate`, `coreapi/terraform.tfstate`.

### Developer Setup

Run these before `plan`/`apply` on a fresh device or repo clone:

```
source ../../../helpers/load-aws-creds.sh
terraform init -reconfigure
```

To migrate from local state to remote S3:

```
terraform init -migrate-state
```

To verify you're reading remote state:

```
terraform state pull | head
```

If backend details change (bucket/region/table), re-run:

```
terraform init -reconfigure
```

- NAT Gateway using an existing Elastic IP
- Private subnets across AZs (a/b/c)
- Private route table with `0.0.0.0/0` via NAT

## Inputs

- `aws_region`: AWS region (default `us-east-2`)
- `environment`: env label (default `dev`)
- `vpc_id`: target VPC
- `public_subnet_id`: public subnet to host the NAT
- `nat_eip_allocation_id`: existing EIP allocation ID

- `availability_zones`: AZs for private subnets

- `private_subnet_cidrs`: CIDRs per AZ

See `shared.tfvars.example` for a template.

## Outputs

- `nat_gateway_id`
- `nat_gateway_public_ip`
- `private_subnet_ids`
- `private_route_table_id`

## Usage

```zsh
cd environments/dev/shared
terraform init
terraform plan -var-file=shared.tfvars
terraform apply -var-file=shared.tfvars
```

## Notes

- Workloads placed in `private_subnet_ids` egress via the NAT and share the same public IP.
- ALBs and internet-facing components should remain in public subnets.
- Other app stacks can read these outputs (e.g., via `terraform_remote_state`) to use the private subnets.

## Imports Completed (Dec 2, 2025)

The following existing AWS resources are now managed by Terraform in this stack:

- NAT Gateway: `nat-00f8934c3a7699141` (`aws_nat_gateway.shared[0]`)
- Private Route Table: `rtb-06f3afacca78c6bf0` (`aws_route_table.private[0]`)
- Default Route to NAT: `rtb-06f3afacca78c6bf0_0.0.0.0/0` (`aws_route.private_default[0]`)
- Private Subnets:
  - `subnet-07d764f0c1364d1df` (us-east-2a) (`aws_subnet.private["us-east-2a"]`)
  - `subnet-0a6257b50ca241d74` (us-east-2b) (`aws_subnet.private["us-east-2b"]`)
  - `subnet-08ca613f0b82ef176` (us-east-2c) (`aws_subnet.private["us-east-2c"]`)
- Route Table Associations (imported as `subnet_id/route_table_id`):
  - us-east-2a → `subnet-07d764f0c1364d1df/rtb-06f3afacca78c6bf0`
  - us-east-2b → `subnet-0a6257b50ca241d74/rtb-06f3afacca78c6bf0`
  - us-east-2c → `subnet-08ca613f0b82ef176/rtb-06f3afacca78c6bf0`

Additionally, the ECS Task Execution role is centralized here and exported via outputs:

- Role Name: `ecsTaskExecutionRole`
- Role ARN: see `outputs.tf`

## Configuration Toggles

- `enable_networking` (bool): controls creation/refresh of NAT, private subnets, route table, default route.
- `enable_associations` (bool): controls creation/refresh of route table associations.

These toggles help avoid refresh-time evaluation errors during imports. For normal operation keep both set to `true`.

## Usage (with toggles)

```bash
cd environments/dev/shared
../../../terraform.sh plan -var-file=./shared.tfvars.example -var enable_networking=true -var enable_associations=true
../../../terraform.sh apply -var-file=./shared.tfvars.example -var enable_networking=true -var enable_associations=true
```

## Terraform Technical Reference

### Providers

| Name | Version |
| ---- | ------- |
| aws  | ~> 6.0  |

### Resources

| Name                                                                                                                                                                                                            | Type        |
| --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------- |
| [aws_db_instance.core_dev](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/db_instance)                                                                                             | resource    |
| [aws_db_instance.qualexa_dev_db](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/db_instance)                                                                                       | resource    |
| [aws_eip.nat](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/eip)                                                                                                               | data source |
| [aws_iam_role.ecs_task_execution_role](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role)                                                                                    | resource    |
| [aws_iam_role_policy_attachment.ecs_exec_base](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment)                                                          | resource    |
| [aws_iam_role_policy_attachment.ecs_exec_s3](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment)                                                            | resource    |
| [aws_iam_role_policy_attachment.ecs_exec_secrets](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment)                                                       | resource    |
| [aws_iam_role_policy_attachment.ecs_exec_sqs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment)                                                           | resource    |
| [aws_nat_gateway.shared](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/nat_gateway)                                                                                               | resource    |
| [aws_route.private_default](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route)                                                                                                  | resource    |
| [aws_route_table.private](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route_table)                                                                                              | resource    |
| [aws_route_table_association.private_assoc](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route_table_association)                                                                | resource    |
| [aws_s3_bucket.avesis_edi_dev](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket)                                                                                           | resource    |
| [aws_s3_bucket.edifilesdev](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket)                                                                                              | resource    |
| [aws_s3_bucket.qhs_xfer](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket)                                                                                                 | resource    |
| [aws_s3_bucket.qualexa_cotiviti](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket)                                                                                         | resource    |
| [aws_s3_bucket.qualexadevfiles](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket)                                                                                          | resource    |
| [aws_s3_bucket.terraform_state_bucket_dev1925](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket)                                                                           | resource    |
| [aws_s3_bucket_public_access_block.avesis_edi_dev](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_public_access_block)                                                   | resource    |
| [aws_s3_bucket_public_access_block.edifilesdev](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_public_access_block)                                                      | resource    |
| [aws_s3_bucket_public_access_block.qhs_xfer](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_public_access_block)                                                         | resource    |
| [aws_s3_bucket_public_access_block.qualexa_cotiviti](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_public_access_block)                                                 | resource    |
| [aws_s3_bucket_public_access_block.qualexadevfiles](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_public_access_block)                                                  | resource    |
| [aws_s3_bucket_public_access_block.terraform_state_bucket_dev1925](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_public_access_block)                                   | resource    |
| [aws_s3_bucket_server_side_encryption_configuration.avesis_edi_dev](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_server_side_encryption_configuration)                 | resource    |
| [aws_s3_bucket_server_side_encryption_configuration.edifilesdev](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_server_side_encryption_configuration)                    | resource    |
| [aws_s3_bucket_server_side_encryption_configuration.qhs_xfer](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_server_side_encryption_configuration)                       | resource    |
| [aws_s3_bucket_server_side_encryption_configuration.qualexa_cotiviti](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_server_side_encryption_configuration)               | resource    |
| [aws_s3_bucket_server_side_encryption_configuration.qualexadevfiles](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_server_side_encryption_configuration)                | resource    |
| [aws_s3_bucket_server_side_encryption_configuration.terraform_state_bucket_dev1925](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_server_side_encryption_configuration) | resource    |
| [aws_s3_bucket_versioning.terraform_state_bucket_dev1925](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_versioning)                                                     | resource    |
| [aws_secretsmanager_secret.sftp_config](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/secretsmanager_secret)                                                                      | resource    |
| [aws_secretsmanager_secret.smtp_config](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/secretsmanager_secret)                                                                      | resource    |
| [aws_secretsmanager_secret_version.sftp_config](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/secretsmanager_secret_version)                                                      | resource    |
| [aws_secretsmanager_secret_version.smtp_config](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/secretsmanager_secret_version)                                                      | resource    |
| [aws_subnet.private](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/subnet)                                                                                                        | resource    |

### Inputs

| Name                     | Description                                                       | Type           | Default                                      | Required |
| ------------------------ | ----------------------------------------------------------------- | -------------- | -------------------------------------------- | :------: |
| availability_zones       | AZs for private subnets (order must match private_subnet_cidrs)   | `list(string)` | `["us-east-2a", "us-east-2b", "us-east-2c"]` |    no    |
| aws_region               | AWS region to use                                                 | `string`       | `"us-east-2"`                                |    no    |
| enable_associations      | Enable route table associations for private subnets               | `bool`         | `true`                                       |    no    |
| enable_networking        | Enable creation of NAT, private subnets, routes, and associations | `bool`         | `true`                                       |    no    |
| environment              | Deployment environment name (e.g., dev, staging, prod)            | `string`       | `"dev"`                                      |    no    |
| nat_eip_allocation_id    | Existing Elastic IP allocation ID to attach to the NAT gateway    | `string`       | n/a                                          |   yes    |
| private_subnet_cidrs     | CIDR blocks for private subnets (non-overlapping within VPC)      | `list(string)` | `[`                                          |    no    |
| public_subnet_id         | Public subnet ID where the NAT gateway should reside              | `string`       | n/a                                          |   yes    |
| sftp_config              | SFTP configuration for Nations Benefits                           | `object(`      | n/a                                          |   yes    |
| smtp_config              | SMTP configuration for Office 365 (Qualexa Healthcare)            | `object(`      | n/a                                          |   yes    |
| task_execution_role_name | Name of the ECS task execution IAM role (shared)                  | `string`       | `"ecsTaskExecutionRole"`                     |    no    |
| vpc_id                   | Target VPC ID where the NAT gateway and subnets will be created   | `string`       | n/a                                          |   yes    |

### Outputs

| Name                         | Description                                               |
| ---------------------------- | --------------------------------------------------------- |
| ecs_task_execution_role_arn  | ARN of the shared ECS task execution role                 |
| ecs_task_execution_role_name | Name of the shared ECS task execution role                |
| nat_gateway_id               | ID of the created NAT gateway                             |
| nat_gateway_public_ip        | Public IP of the NAT gateway                              |
| private_route_table_id       | ID of the private route table                             |
| private_subnet_ids           | IDs of the created private subnets                        |
| sftp_config_secret_arn       | ARN of the SFTP configuration secret for Nations Benefits |
| smtp_config_secret_arn       | ARN of the SMTP configuration secret for Office 365       |
