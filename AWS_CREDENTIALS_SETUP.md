# AWS Credentials Setup for Terraform

This guide explains how to fix the "No valid credential sources found" error when using Terraform with AWS.

## Problem

Terraform cannot automatically use AWS SSO/CLI credentials without explicit configuration.

## Solutions

### Option 1: Quick Fix (Per Session)

Before running any Terraform commands, load credentials:

```bash
source ../../../helpers/load-aws-creds.sh
```

Then run Terraform normally:

```bash
terraform init
terraform plan -var-file=coreapi.tfvars
terraform apply -var-file=coreapi.tfvars
```

### Option 2: One-Command Solution

Use the Terraform wrapper script:

```bash
./terraform.sh plan -var-file=coreapi.tfvars
./terraform.sh apply -var-file=coreapi.tfvars
```

### Option 3: Permanent Solution (Recommended)

Add helper functions to your shell profile:

1. Add to your `~/.bashrc` or `~/.zshrc`:

   ```bash
   source ~/[Your Clone Directory]/infrastructure/helpers/terraform-helpers.sh
   ```

2. Reload your shell:

   ```bash
   source ~/.bashrc  # or source ~/.zshrc
   ```

3. Now you can use `tf` instead of `terraform`:

   ```bash
   tf init
   tf plan -var-file=coreapi.tfvars
   tf apply -var-file=coreapi.tfvars
   ```

   Or use the aliases:

   ```bash
   tfi          # terraform init
   tfp          # terraform plan
   tfa          # terraform apply
   tfd          # terraform destroy
   ```

## How It Works

The solution uses `aws configure export-credentials --format env` to export your AWS CLI credentials as environment variables that Terraform can read:

- `AWS_ACCESS_KEY_ID`
- `AWS_SECRET_ACCESS_KEY`
- `AWS_SESSION_TOKEN` (if using SSO)
- `AWS_REGION`

## Troubleshooting

If you still get authentication errors:

1. **Check AWS CLI login:**

   ```bash
   aws sts get-caller-identity
   ```

2. **Re-login if needed:**

   ```bash
   aws sso login
   ```

3. **Manually export credentials:**

   ```bash
   eval "$(aws configure export-credentials --format env)"
   echo $AWS_ACCESS_KEY_ID  # Should show your key
   ```

## Files Created

- `helpers/load-aws-creds.sh` - Quick credential loader for current session
- `terraform.sh` - Wrapper script that auto-loads credentials
- `helpers/terraform-helpers.sh` - Shell functions for permanent solution

## Security Notes

- Credentials are only exported to your current shell session
- They are not stored permanently
- You need to reload them when starting a new terminal session (unless using Option 3)
