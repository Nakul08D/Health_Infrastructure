#!/bin/bash

# Terraform Wrapper Script
# Ensures AWS credentials are available and valid before running Terraform

set -euo pipefail

echo "Loading AWS credentials..."

# Respect configured profile/region if provided
PROFILE=${AWS_PROFILE:-}
REGION=${AWS_REGION:-${AWS_DEFAULT_REGION:-us-east-2}}

# Attempt to export credentials for the selected profile
if [ -n "$PROFILE" ]; then
    eval "$(aws configure export-credentials --format env --profile "$PROFILE" 2>/dev/null)" || true
else
    eval "$(aws configure export-credentials --format env 2>/dev/null)" || true
fi

# Set region envs consistently
export AWS_REGION="$REGION"
export AWS_DEFAULT_REGION="$REGION"

# Validate credentials (catch expired tokens early)
if aws sts get-caller-identity >/dev/null 2>&1; then
    echo "✓ AWS credentials exported successfully"
    echo "  Account: $(aws sts get-caller-identity --query Account --output text 2>/dev/null || echo 'N/A')"
    echo "  Region: ${AWS_REGION}"
else
    echo "⚠ AWS credentials invalid or expired."
    if [ -n "$PROFILE" ]; then
        echo "Run: aws sso login --profile $PROFILE"
    else
        echo "Run: aws configure sso && aws sso login"
    fi
    exit 1
fi

echo ""
echo "Running: terraform $@"
echo ""

terraform "$@"
