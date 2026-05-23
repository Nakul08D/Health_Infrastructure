# Shared Infrastructure - Production Environment

This stack manages shared infrastructure resources for the production environment, including NAT Gateway, private subnets, and ECS IAM roles.

## Overview

This configuration creates:

- **NAT Gateway**: Using existing Elastic IP `eipalloc-xxxxxxxxxxxxxxxxx`
- **Private Subnets**: Six private subnets across multiple availability zones (us-east-1a through us-east-1f)
- **Route Tables**: Private route table with routes to NAT Gateway
- **ECS IAM Role**: Shared task execution role for ECS services

## Architecture

### Networking Components

- **Elastic IP**: `eipalloc-xxxxxxxxxxxxxxxxx` (pre-allocated)
- **NAT Gateway**: Deployed in a public subnet for private subnet internet access
- **Private Subnets**: Non-routable subnets for internal resources
- **Route Table**: Routes 0.0.0.0/0 traffic through NAT Gateway

### IAM Components

- **ECS Task Execution Role**: Shared role with policies for ECS, S3, SQS, and Secrets Manager

## Prerequisites

Before deploying, ensure you have:

1. AWS credentials configured
2. Terraform installed (>= 1.0)
3. S3 bucket for Terraform state storage
4. DynamoDB table for state locking
5. Existing VPC and public subnet IDs
6. Elastic IP allocation ID: `eipalloc-xxxxxxxxxxxxxxxxx`

## Usage

### 1. Copy and configure variables

```zsh
cd environments/prod/shared
cp shared.tfvars.example shared.tfvars
# Edit shared.tfvars with your VPC and subnet IDs
```

**Important**: Update the following values in `shared.tfvars`:

- `vpc_id`: Your production VPC ID
- `public_subnet_id`: Public subnet where NAT Gateway will be deployed
- Adjust `private_subnet_cidrs` if needed to match your VPC CIDR ranges

### 2. Initialize Terraform

```zsh
terraform init -backend-config=backend.tfvars
```

### 3. Plan and Apply

```zsh
terraform plan -var-file=shared.tfvars
terraform apply -var-file=shared.tfvars
```

## Configuration Variables

### Required Variables

- `vpc_id`: Target VPC ID
- `public_subnet_id`: Public subnet for NAT Gateway
- `nat_eip_allocation_id`: Elastic IP allocation ID (eipalloc-xxxxxxxxxxxxxxxxx)

### Optional Variables

- `aws_region`: AWS region (default: us-east-1)
- `environment`: Environment name (default: prod)
- `availability_zones`: AZs for private subnets
- `private_subnet_cidrs`: CIDR blocks for private subnets
- `enable_networking`: Enable NAT and subnet creation (default: true)
- `enable_associations`: Enable route table associations (default: true)

## Resources Managed

### Networking

- **NAT Gateway** (`aws_nat_gateway.shared`): Provides internet access for private subnets
- **Private Subnets** (`aws_subnet.private`): Six private subnets across AZs (us-east-1a through us-east-1f)
- **Route Table** (`aws_route_table.private`): Private subnet routing
- **Route** (`aws_route.private_default`): Default route to NAT Gateway
- **Route Table Associations**: Links subnets to route table

### IAM

- **ECS Task Execution Role** (`aws_iam_role.ecs_task_execution_role`)
- **Policy Attachments**: ECS, S3, SQS, and Secrets Manager policies

## Outputs

The following outputs are available after applying:

- `nat_gateway_id`: NAT Gateway ID
- `nat_gateway_public_ip`: Public IP of the NAT Gateway (from Elastic IP)
- `private_subnet_ids`: List of private subnet IDs
- `private_route_table_id`: Private route table ID
- `ecs_task_execution_role_arn`: ECS task execution role ARN
- `ecs_task_execution_role_name`: ECS task execution role name

## Using Shared Resources

Other Terraform stacks in the prod environment can reference these outputs using remote state:

```terraform
data "terraform_remote_state" "shared" {
  backend = "s3"
  config = {
    bucket = "terraform-state-bucket-dev1925"
    key    = "shared-prod/terraform.tfstate"
    region = "us-east-1"
  }
}

# Reference outputs
subnet_ids = data.terraform_remote_state.shared.outputs.private_subnet_ids
```

## Important Notes

- The Elastic IP (`eipalloc-xxxxxxxxxxxxxxxxx`) must exist before applying
- Ensure CIDR blocks don't overlap with existing subnets in your VPC
- NAT Gateway incurs hourly charges and data transfer costs
- Changes to route tables may affect running resources
- Test in a non-production environment first

## Terraform Technical Reference

### Providers

| Name | Version |
| ---- | ------- |
| aws  | ~> 6.0  |

### Resources

| Name                                                                                                                                                      | Type        |
| --------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------- |
| [aws_eip.nat](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/eip)                                                         | data source |
| [aws_iam_role.ecs_task_execution_role](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role)                              | resource    |
| [aws_iam_role_policy_attachment.ecs_exec_base](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment)    | resource    |
| [aws_iam_role_policy_attachment.ecs_exec_s3](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment)      | resource    |
| [aws_iam_role_policy_attachment.ecs_exec_secrets](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment) | resource    |
| [aws_iam_role_policy_attachment.ecs_exec_sqs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment)     | resource    |
| [aws_nat_gateway.shared](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/nat_gateway)                                         | resource    |
| [aws_route.private_default](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route)                                            | resource    |
| [aws_route_table.private](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route_table)                                        | resource    |
| [aws_route_table_association.private_assoc](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route_table_association)          | resource    |
| [aws_subnet.private](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/subnet)                                                  | resource    |

### Inputs

| Name                     | Description                                                       | Type           | Default                                                                                | Required |
| ------------------------ | ----------------------------------------------------------------- | -------------- | -------------------------------------------------------------------------------------- | :------: |
| availability_zones       | AZs for private subnets (order must match private_subnet_cidrs)   | `list(string)` | `["us-east-1a", "us-east-1b", "us-east-1c", "us-east-1d", "us-east-1e", "us-east-1f"]` |    no    |
| aws_profile              | AWS CLI profile to use                                            | `string`       | `"default"`                                                                            |    no    |
| aws_region               | AWS region to use                                                 | `string`       | `"us-east-1"`                                                                          |    no    |
| enable_associations      | Enable route table associations for private subnets               | `bool`         | `true`                                                                                 |    no    |
| enable_networking        | Enable creation of NAT, private subnets, routes, and associations | `bool`         | `true`                                                                                 |    no    |
| environment              | Deployment environment name (e.g., dev, staging, prod)            | `string`       | `"prod"`                                                                               |    no    |
| nat_eip_allocation_id    | Existing Elastic IP allocation ID to attach to the NAT gateway    | `string`       | n/a                                                                                    |   yes    |
| private_subnet_cidrs     | CIDR blocks for private subnets (non-overlapping within VPC)      | `list(string)` | `[`                                                                                    |    no    |
| public_subnet_id         | Public subnet ID where the NAT gateway should reside              | `string`       | n/a                                                                                    |   yes    |
| task_execution_role_name | Name of the ECS task execution IAM role (shared)                  | `string`       | `"ecsTaskExecutionRole-prod"`                                                          |    no    |
| vpc_id                   | Target VPC ID where the NAT gateway and subnets will be created   | `string`       | n/a                                                                                    |   yes    |

### Outputs

| Name                         | Description                                |
| ---------------------------- | ------------------------------------------ |
| ecs_task_execution_role_arn  | ARN of the shared ECS task execution role  |
| ecs_task_execution_role_name | Name of the shared ECS task execution role |
| nat_gateway_id               | ID of the created NAT gateway              |
| nat_gateway_public_ip        | Public IP of the NAT gateway               |
| private_route_table_id       | ID of the private route table              |
| private_subnet_ids           | IDs of the created private subnets         |
