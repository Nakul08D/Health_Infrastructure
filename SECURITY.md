# Security Guidelines

## Pre-Commit Hooks for Secret Detection

This repository uses pre-commit hooks to prevent committing sensitive information.

### Setup Instructions

1. **Install pre-commit** (one-time setup):

   ```bash
   # Using pip
   pip install pre-commit

   # Or using homebrew (macOS)
   brew install pre-commit

   # Or using apt (Ubuntu/Debian)
   sudo apt install pre-commit
   ```

2. **Install the git hooks** (one-time per repository):

   ```bash
   cd infrastructure
   pre-commit install
   ```

3. **Create initial secrets baseline** (optional, for existing repos):

   ```bash
   detect-secrets scan > .secrets.baseline
   ```

### What Gets Checked

The pre-commit hooks will automatically run before each commit and check for:

- ✅ **Secrets Detection**: AWS keys, passwords, private keys, API tokens
- ✅ **AWS-Specific Patterns**: Access keys, secret keys, session tokens
- ✅ **Private Keys**: RSA, SSH, PEM files
- ✅ **Terraform Validation**: Syntax and formatting
- ✅ **Large Files**: Files over 1MB
- ✅ **Merge Conflicts**: Unresolved conflict markers

### Usage

#### Automatic (Recommended)

Hooks run automatically on `git commit`:

```bash
git add .
git commit -m "Your commit message"
# Pre-commit hooks will run automatically
```

#### Manual Testing

Run hooks on all files without committing:

```bash
pre-commit run --all-files
```

Run specific hook:

```bash
pre-commit run detect-secrets --all-files
pre-commit run terraform_fmt --all-files
```

### If a Secret is Detected

If the hook detects a potential secret:

1. **Review the detection** - Check if it's a real secret or false positive
2. **If it's a real secret**:
   - Remove the secret from your code
   - Use AWS Secrets Manager (already configured in this repo)
   - Use environment variables or `.tfvars` files (already in `.gitignore`)
3. **If it's a false positive**:

   - Add to `.secrets.baseline`:

     ```bash
     detect-secrets scan --baseline .secrets.baseline
     ```

### Bypassing Hooks (Emergency Only)

⚠️ **NOT RECOMMENDED** - Only use in emergencies:

```bash
git commit --no-verify -m "Emergency commit"
```

## File Tracking Guide

### ✅ COMMIT These Files (Safe)

- `.pre-commit-config.yaml` - Hook configuration
- `.secrets.baseline` - Detected secrets baseline (see details below)
- `.gitignore` - Git ignore rules
- `SECURITY.md` - Security policies
- `*.tfvars.example` - Example configuration templates

### ❌ NEVER COMMIT These Files (Secrets)

- `*.tfvars` - Actual Terraform variables with secrets
- `*.tfvars.json` - JSON Terraform variables with secrets
- `.env` - Environment variables with secrets
- `*.pem`, `*.key` - Private keys
- AWS credentials files
- Any file with passwords, API keys, or tokens

## About .secrets.baseline

### What is it?

The `.secrets.baseline` file is a JSON file created by `detect-secrets` that tracks:

- Detected potential secrets in the codebase
- Which ones have been reviewed and approved
- False positives that should be ignored

### Is it safe to commit?

✅ **YES - It's completely safe and should be committed!**

**Why it's safe:**

- It does NOT contain actual secret values
- It only contains detected patterns and hashes
- It's similar to a `.lock` file or dependency manifest

**Why it should be committed:**

- Ensures all developers have the same baseline
- Prevents repeated false positive warnings
- Provides consistent experience across the team
- Documents what patterns have been reviewed
- Helps new developers avoid noise

### Example .secrets.baseline Entry

```json
{
  "version": "1.4.0",
  "plugins_used": [...],
  "results": {
    "environments/dev/shared/shared.tfvars.example": [
      {
        "type": "Keyword Pattern",
        "filename": "environments/dev/shared/shared.tfvars.example",
        "hashed_secret": "[hash-value-example-only]",
        "is_verified": false,
        "line_number": 15
      }
    ]
  },
  "generated_at": "2026-01-15T00:00:00Z"
}
```

The hashes prevent actual secrets from being visible if the file is accidentally exposed.

### Maintaining .secrets.baseline

When you get a false positive:

```bash
# Review the detection
# If it's a false positive, add to baseline
detect-secrets scan --baseline .secrets.baseline

# Commit the updated baseline
git add .secrets.baseline
git commit -m "Update secrets baseline with approved patterns"
```

## Files That Should NEVER Be Committed

- ❌ `*.tfvars` (except `*.tfvars.example`)
- ❌ `.env` files (except `.env.example`)
- ❌ `*.pem`, `*.key` files
- ❌ AWS credentials
- ❌ Database passwords
- ❌ API keys or tokens

## Proper Secret Management

### Use AWS Secrets Manager

All secrets in this repository should be stored in AWS Secrets Manager:

```terraform
# Example: Store secrets in Secrets Manager
resource "aws_secretsmanager_secret" "example" {
  name        = "myapp/config"
  description = "Application configuration"
}

resource "aws_secretsmanager_secret_version" "example" {
  secret_id     = aws_secretsmanager_secret.example.id
  secret_string = jsonencode(var.secrets_config)
}
```

### Mark Variables as Sensitive

Always mark sensitive variables in Terraform:

```terraform
variable "db_password" {
  description = "Database password"
  type        = string
  sensitive   = true  # Important!
}
```

### Use .tfvars.example Templates

Provide example files with placeholder values:

```terraform
# shared.tfvars.example
smtp_config = {
  username = "EXAMPLE_USERNAME_PLACEHOLDER"  # pragma: allowlist secret
  password = "EXAMPLE_PASSWORD_PLACEHOLDER"  # pragma: allowlist secret
  host     = "smtp.example.com"
  port     = "587"
}
```

## Incident Response

If a secret was accidentally committed:

1. **Rotate the secret immediately** in AWS/service
2. **Remove from git history**:

   ```bash
   # Using git-filter-repo (recommended)
   git filter-repo --path-glob '**/secret-file.tfvars' --invert-paths

   # Or using BFG Repo-Cleaner
   bfg --delete-files secret-file.tfvars
   ```

3. **Force push** (coordinate with team):

   ```bash
   git push origin --force --all
   ```

4. **Notify team members** to re-clone the repository

## Additional Security Tools

### AWS-Specific Secret Scanner

Install `git-secrets` for additional AWS protection:

```bash
# macOS
brew install git-secrets

# Ubuntu/Debian
git clone https://github.com/awslabs/git-secrets.git
cd git-secrets
sudo make install

# Setup in repo
git secrets --install
git secrets --register-aws
```

### TruffleHog (Deep History Scan)

Scan entire git history for secrets:

```bash
# Using Docker
docker run --rm -v $(pwd):/repo trufflesecurity/trufflehog:latest \
  git file:///repo --only-verified

# Or install locally
pip install trufflehog
trufflehog git file://. --only-verified
```

## Continuous Integration

Pre-commit hooks also run in CI/CD pipelines to catch any bypassed checks.

## Questions?

Contact the infrastructure team or refer to:

- [AWS Secrets Manager Documentation](https://docs.aws.amazon.com/secretsmanager/)
- [Pre-commit Documentation](https://pre-commit.com/)
- [Detect Secrets Documentation](https://github.com/Yelp/detect-secrets)
