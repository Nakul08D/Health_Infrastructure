# AWS Terraform Helper Functions
# Add this to your ~/.bashrc or ~/.zshrc to make it permanent

# Function to load AWS credentials for Terraform
tf-creds() {
    if eval "$(aws configure export-credentials --format env 2>/dev/null)"; then
        echo "✓ AWS credentials loaded"
        echo "  Account: $(aws sts get-caller-identity --query Account --output text 2>/dev/null)"
        echo "  Region: ${AWS_REGION:-us-east-2}"
    else
        echo "⚠ Could not load credentials. Try: aws sso login"
        return 1
    fi
}

# Terraform wrapper that auto-loads credentials
tf() {
    # Load credentials
    eval "$(aws configure export-credentials --format env 2>/dev/null)" || {
        echo "⚠ AWS credentials not available. Run: aws sso login"
        return 1
    }

    # Run terraform
    terraform "$@"
}

# Quick alias for common terraform commands
alias tfi='tf init'
alias tfp='tf plan'
alias tfa='tf apply'
alias tfd='tf destroy'

echo "✓ Terraform AWS helpers loaded. Use 'tf' instead of 'terraform' or run 'tf-creds' to load credentials manually."
