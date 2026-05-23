SigNoz (QA, us-west-1) - EC2 + ALB Deployment

This component provisions a QA SigNoz environment in us-west-1 using a single EC2 instance behind an Application Load Balancer (ALB), with security groups, an attached EBS volume, and outputs to quickly find the instance and ALB details.

## Prerequisites

- AWS credentials loaded for the target account and region.
  - See [helpers/load-aws-creds.sh](../../../helpers/load-aws-creds.sh) or use the wrapper `terraform.sh`.
- Terraform backend initialized across components.
  - See [helpers/init-terraform-backends.sh](../../../helpers/init-terraform-backends.sh).
- Existing VPC and subnets in us-west-1.
  - QA VPC and subnet IDs should be set in signoz.tfvars.
- Optional: ACM certificate in us-west-1 if you plan to enable HTTPS on the ALB.

## Files

- [environments/qa/signoz/main.tf](./main.tf): EC2 instance, ALB, target group, listeners, SGs, EBS.
- [environments/qa/signoz/variables.tf](./variables.tf): Inputs for region, environment, networking, names.
- [environments/qa/signoz/outputs.tf](./outputs.tf): Instance and ALB details, friendly URL.
- [environments/qa/signoz/signoz.tfvars.example](./signoz.tfvars.example): Example QA values.
- [environments/qa/signoz/signoz.tfvars](./signoz.tfvars): Your environment-specific configuration.

## Configuration

1. Copy and edit variables:
   ```bash
   cd environments/qa/signoz
   cp signoz.tfvars.example signoz.tfvars
   # Edit signoz.tfvars with your QA VPC, subnets, key pair, names, etc.
   ```
2. Ensure `aws_region = "us-west-1"` and `environment = "qa"` in signoz.tfvars (or rely on defaults in variables.tf).
3. Provide valid values for:
   - `vpc_id`
   - `subnet_id` (for the EC2 instance)
   - `alb_subnet_ids` (list, for the ALB)
   - `key_name` (existing EC2 key pair in us-west-1)
   - Optional names for instance, ALB, security groups, target group

## Deploy

Use the repo wrapper to auto-load AWS credentials (preferred):

```bash
# From environments/qa/signoz
../../../terraform.sh init
../../../terraform.sh plan -var-file=signoz.tfvars
../../../terraform.sh apply -var-file=signoz.tfvars
```

Alternatively, load credentials and run Terraform directly:

```bash
# One-time per session
source ../../../helpers/load-aws-creds.sh

terraform init
terraform plan -var-file=signoz.tfvars
terraform apply -var-file=signoz.tfvars
```

## Outputs

After apply, useful outputs include:

- `instance_id`: EC2 instance ID
- `instance_public_ip`: Public IP (if enabled)
- `alb_dns_name`: ALB DNS
- `signoz_url`: Friendly http URL to access SigNoz via ALB
- `security_group_id`: Primary SG for the instance

Show outputs:

```bash
terraform output
terraform output -json | jq
```

## Access & Installation

- Access the UI: open the `signoz_url` output (HTTP). If HTTPS is desired, add an ACM certificate and configure the HTTPS listener.
- SSH to the instance for SigNoz installation/management (ensure your IP is allowed in the SG):
  ```bash
  ssh -i /path/to/key.pem ec2-user@<instance_public_ip>
  ```
- Follow SigNoz’s official install docs for EC2/Docker Compose:
  - https://signoz.io/docs/install/ (select the appropriate Linux/Docker path)

## Optional HTTPS (ACM)

- Create/import an ACM certificate in us-west-1.
- Add the certificate ARN to the HTTPS listener (uncomment/configure in main.tf).
- Re-run plan/apply.

## Troubleshooting

- Credentials errors: ensure AWS SSO/keys are loaded.
  - Use [helpers/terraform-helpers.sh](../../../helpers/terraform-helpers.sh) or [helpers/load-aws-creds.sh](../../../helpers/load-aws-creds.sh).
- Backend issues: run [helpers/init-terraform-backends.sh](../../../helpers/init-terraform-backends.sh) and verify S3/DynamoDB exist.
- ALB health: check target group health, instance SG rules, and instance service availability.
- Region mismatches: confirm AMI, subnets, and certificate are in us-west-1.

## Clean Up

To remove QA SigNoz resources:

```bash
terraform destroy -var-file=signoz.tfvars
```
