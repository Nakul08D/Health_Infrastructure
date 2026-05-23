# Infrastructure

Home of our cloud configuration and automation. This repo contains Terraform modules and helper scripts to provision and manage infrastructure across multiple environments (Dev, QA, and Prod).

## Repository Structure

Top-level folders and their roles:

- `terraform.sh`: The primary entry point for all Terraform operations. Handles AWS credential export and validation automatically.
- `environments/`: Environment-specific Terraform code (Dev, QA, Prod).
- `helpers/`: Bash utilities to initialize Terraform backends, import resources, and common helper functions.

### Environments & Components

Each environment is divided into components that manage their own remote state and can be planned/applied independently.

#### 🛠️ Dev (`environments/dev`)

- **shared**: Base networking (VPC, subnets, SGs) and shared resources.
- **coreapi**: Core API service infrastructure.
- **claims-web**: Claims web application infrastructure.
- **directory-web**: Directory web application infrastructure.
- **enroll-web**: Enrollment web application infrastructure.
- **data-pipelines-python**: Python-based data pipelines and schedulers.
- **keycloak**: Identity and access management.
- **signoz**: Observability and monitoring stack.

#### 🧪 QA (`environments/qa`)

- **shared**: QA networking and shared resources.
- **coreapi**: QA core API service.
- **claims-web**: QA claims web app.
- **directory-web**: QA directory web app.
- **enroll-web**: QA enrollment web app.
- **data-pipelines-python**: QA data pipelines.
- **keycloak**: QA identity management.
- **signoz**: QA observability stack.

#### 🚀 Prod (`environments/prod`)

- **shared**: Production networking and shared resources (includes Lambda utilities).
- **coreapi**: Production core API service.
- **data-pipelines-python**: Production data pipelines.
- **keycloak**: Production identity management.

## Remote State & Locking

Terraform state is stored in S3 and protected with DynamoDB locking.

- **S3 Bucket**: `terraform-state-bucket-dev1925` (Dev/QA) or Prod-specific bucket
- **AWS Region**: `us-east-2`
- **DynamoDB Table**: `terraform-locks-dev` (Dev/QA) or Prod-specific table

## Usage

All Terraform commands should be run through the `terraform.sh` wrapper script. This ensures you are authenticated and target the correct AWS region before any operations.

### Basic Workflow

```bash
# 1) Navigate to the component directory
cd environments/dev/coreapi

# 2) Initialize (if first time)
../../../terraform.sh init

# 3) Plan changes
../../../terraform.sh plan -var-file=coreapi.tfvars

# 4) Apply changes
../../../terraform.sh apply -var-file=coreapi.tfvars
```

### AWS Credentials

The `terraform.sh` script automatically attempts to export credentials from your local AWS config.

- If you use profiles: `export AWS_PROFILE=your-profile-name` before running.
- If tokens are expired, follow the prompts to run `aws sso login`.

## Security and Pre-Commit Hooks

This repository uses pre-commit hooks to prevent secrets from being committed.

### Quick Setup

```bash
# Install the hooks
pre-commit install
```

After setup, hooks automatically run on every commit to check for AWS credentials, API keys, and Terraform formatting. See [SECURITY.md](SECURITY.md) for more details.

## Further Documentation

- [SECURITY.md](SECURITY.md): Security practices and pre-commit setup.
- [AWS_CREDENTIALS_SETUP.md](AWS_CREDENTIALS_SETUP.md): Guide for configuring local AWS access.
- Component-specific READMEs are located within their respective directories.
