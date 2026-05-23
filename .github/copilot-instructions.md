# Infrastructure Repository - AI Coding Guide

## Project Overview

Multi-environment Terraform infrastructure managing AWS resources for microservices architecture. Components: shared networking, APIs (CoreAPI), data pipelines, web applications (directory-web, claims-web), and identity management (Keycloak). Each component has isolated state with S3 backend + DynamoDB locking.

## Architecture

**Component Isolation**: Each service under `environments/{env}/{component}/` has independent:
- Remote state key (e.g., `coreapi/terraform.tfstate`)
- Backend config in `backend.tf`
- Variables/tfvars/outputs
- Can be planned/applied independently

**Networking Pattern**: 
- `shared/` component owns VPC, NAT Gateway (using existing EIP), public/private subnets
- Services reference shared outputs: private subnet IDs for ECS tasks, public for ALBs
- ALB in public subnets, ECS tasks in private with NAT egress

**Standard Stack**: ECS Fargate + ALB + RDS/DynamoDB + ECR + CloudWatch Logs + Secrets Manager

## Critical Workflows

### AWS Authentication (REQUIRED before ANY terraform command)
```bash
source helpers/load-aws-creds.sh  # Per-session credential export
# OR use wrapper: ./terraform.sh plan -var-file=...
# OR add to shell profile: source ~/[path]/helpers/terraform-helpers.sh
```

Without this, you get "No valid credential sources found". Uses `aws configure export-credentials --format env` to export SSO credentials as env vars.

### First-Time Setup
```bash
bash helpers/init-terraform-backends.sh  # Verifies S3/DynamoDB, inits all components
cd environments/dev/{component}
cp {component}.tfvars.example {component}.tfvars  # Edit values
```

### Standard Component Workflow
```bash
cd environments/dev/{component}
terraform plan -var-file={component}.tfvars
terraform apply -var-file={component}.tfvars
```

### Importing Existing Resources
Use component-specific `import_all.sh` scripts (see [coreapi/import_all.sh](../environments/dev/coreapi/import_all.sh), [data-pipelines-python/import_all.sh](../environments/dev/data-pipelines-python/import_all.sh)). Pattern: `terraform import -var-file=... aws_resource.name resource_id`

## Repository Structure Conventions

**File Organization** (per component):
- `backend.tf`: S3 backend config with unique state key
- `main.tf`: Resource definitions (locals at top, data sources, resources)
- `variables.tf`: Input variable declarations
- `outputs.tf`: Exported values for cross-component references
- `providers.tf`: AWS provider with version ~> 6.0, default_tags
- `{component}.tfvars.example`: Template for required values
- `README.md`: Component-specific architecture and usage

**Naming Conventions**:
- Resources: `{service}-{env}` (e.g., `coreapi-dev`)
- Tags: Always include `Environment`, `Application`, `ManagedBy = "Terraform"`
- IAM roles: `{component}-{purpose}-{env}` (e.g., `coreapi-task-execution-role-dev`)

## Key Files Reference

- [helpers/terraform-helpers.sh](../helpers/terraform-helpers.sh): Shell functions (`tf`, `tfi`, `tfp`, aliases)
- [helpers/init-terraform-backends.sh](../helpers/init-terraform-backends.sh): Backend initialization script
- [environments/dev/shared/main.tf](../environments/dev/shared/main.tf): NAT Gateway + shared IAM ECS task execution role
- [environments/dev/keycloak/](../environments/dev/keycloak/): Reference for modern ECS Fargate + RDS pattern

## State Management

**Remote State**: 
- Bucket: `terraform-state-bucket-dev1925`
- Region: `us-east-2`
- DynamoDB: `terraform-locks-dev`
- Verify: `terraform state pull | head` inside component

**Component Dependencies**: Use `data "terraform_remote_state"` to reference outputs from other components (see shared networking outputs used by services)

## Common Patterns

**ECS Task Execution Role**: Shared role in `dev/shared/main.tf` with policies for ECS, S3, SQS, Secrets Manager. Services reference via variable.

**Secrets**: Store in AWS Secrets Manager, reference in task definitions:
```terraform
data "aws_secretsmanager_secret" "database" {
  name = var.database_secret_name
}
# Reference in ECS container definition secrets block
```

**ALB + ECS**: ALB in public subnets (`alb_subnet_ids`), ECS tasks in private (`subnet_ids`), no public IPs on tasks.

**Locals for DRY**: Use locals for repeated values (application_name, log_group_name, common_resource_tags)

## Migration & Production Notes

- Dev environment is primary focus; prod structure mirrors dev
- Keycloak component has extensive migration docs: [DEPLOYMENT_READY.md](../environments/dev/keycloak/DEPLOYMENT_READY.md), [MIGRATION_GUIDE.md](../environments/dev/keycloak/MIGRATION_GUIDE.md)
- Always test in dev before prod
- Claims-web component is scaffolding-only (not deployed yet)

## Troubleshooting

**Auth errors**: Run `aws sts get-caller-identity` to verify CLI login, then `source helpers/load-aws-creds.sh`

**State conflicts**: DynamoDB handles locking; if stuck, check table for abandoned locks

**Import failures**: Remove from state first: `terraform state rm {resource}`, then re-import
