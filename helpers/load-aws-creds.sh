#!/bin/bash

# Quick script to load AWS credentials into your current shell
# Usage: source ./load-aws-creds.sh [PROFILE] [REGION]

set -e

PROFILE_ARG=${1:-${AWS_PROFILE:-}}
REGION_ARG=${2:-${AWS_REGION:-${AWS_DEFAULT_REGION:-}}}

# Prefer provided profile; fall back to default if not set
if [ -z "$PROFILE_ARG" ]; then
    if aws configure list-profiles >/dev/null 2>&1; then
        if aws configure list-profiles | grep -q "^default$"; then
            PROFILE_ARG="default"
        else
            PROFILE_ARG="$(aws configure list-profiles | head -1)"
        fi
    fi
fi

# Export credentials from AWS CLI for the chosen profile
if [ -n "$PROFILE_ARG" ]; then
    eval "$(aws configure export-credentials --format env --profile "$PROFILE_ARG" 2>/dev/null)" || true
else
    eval "$(aws configure export-credentials --format env 2>/dev/null)" || true
fi

# Region handling
if [ -n "$REGION_ARG" ]; then
    export AWS_REGION="$REGION_ARG"
    export AWS_DEFAULT_REGION="$REGION_ARG"
fi

# Validate credentials
if aws sts get-caller-identity >/dev/null 2>&1; then
    echo "✓ AWS credentials loaded"
    echo "  Account: $(aws sts get-caller-identity --query Account --output text)"
    echo "  User: $(aws sts get-caller-identity --query Arn --output text)"
    echo "  Region: ${AWS_REGION:-${AWS_DEFAULT_REGION:-us-east-2}}"
    echo ""
    echo "You can now run Terraform commands directly:"
    echo "  terraform init"
    echo "  terraform plan -var-file=coreapi.tfvars"
else
    echo "⚠ AWS credentials invalid or expired."
    echo "Run SSO login (choose the same profile):"
    if [ -n "$PROFILE_ARG" ]; then
        echo "  aws sso login --profile $PROFILE_ARG"
    else
        echo "  aws configure sso && aws sso login"
    fi
    return 1
fi
