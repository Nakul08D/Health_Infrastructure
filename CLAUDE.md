# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Multi-environment Terraform infrastructure for AWS. Manages microservices architecture across Dev, QA, and Prod environments using ECS Fargate, ALB, RDS, and supporting services.

## Essential Commands

```bash
# Run any terraform command (handles AWS auth automatically)
./terraform.sh plan -var-file=component.tfvars
./terraform.sh apply -var-file=component.tfvars
./terraform.sh init

# Alternative: source helpers and use tf() function
source helpers/load-aws-creds.sh
tf plan -var-file=component.tfvars
```

**Auth setup (required before first run):**

```bash
aws configure sso && aws sso login  # Or use AWS_PROFILE
```

**Pre-commit hooks (install once):**

```bash
pre-commit install  # Runs secret scanning on commits
```

## Architecture

### Directory Structure

```text
environments/{dev|qa|prod}/{component}/
  - main.tf: Resource definitions
  - variables.tf: Input variables
  - outputs.tf: Exported values for cross-component refs
  - backend.tf: S3 remote state config
  - providers.tf: AWS provider (~> 6.0)
  - {component}.tfvars.example: Template for config
```

### Component Pattern

Each component has isolated remote state in S3 with DynamoDB locking:

- **State bucket**: `terraform-state-bucket-dev1925` (dev/qa) or prod-specific
- **DynamoDB table**: `terraform-locks-dev` (dev/qa) or prod-specific
- **State key**: `{component}/terraform.tfstate`

### Networking Pattern

- `shared/` component owns VPC, NAT Gateway, private subnets
- Services reference `terraform_remote_state` for private subnet IDs (ECS tasks) and public subnet IDs (ALBs)
- ALB in public subnets, ECS tasks in private subnets with NAT egress

### Standard Stack per Service

- ECS Fargate for compute
- Application Load Balancer (ALB)
- RDS (PostgreSQL/MySQL) or DynamoDB
- ECR for container images
- CloudWatch Logs for logging
- Secrets Manager for secrets

## State Management

**Cross-component references:**

```hcl
data "terraform_remote_state" "shared" {
  backend = "s3"
  config = {
    bucket = "terraform-state-bucket-dev1925"
    key    = "shared/terraform.tfstate"
    region = "us-east-2"
  }
}
```

**Import existing AWS resources:**

```bash
./import_all.sh  # Component-specific import scripts exist
terraform import -var-file=component.tfvars aws_resource.name resource_id
```

## Naming Conventions

- Resources: `{service}-{env}` (e.g., `coreapi-dev`)
- Tags: Always include `Environment`, `Application`, `ManagedBy = "Terraform"`
- IAM roles: `{component}-{purpose}-{env}` (e.g., `coreapi-task-execution-role-dev`)

## Critical Files

- `terraform.sh`: Main wrapper, handles AWS auth
- `helpers/load-aws-creds.sh`: Per-session credential export
- `helpers/terraform-helpers.sh`: Shell functions (`tf()`, `tfp`, `tfa`, aliases)
- `helpers/init-terraform-backends.sh`: Backend initialization
- `.github/copilot-instructions.md`: Additional AI guidance
