#!/usr/bin/env bash
set -euo pipefail

# Quick setup script for pre-commit hooks
# This script installs and configures secret detection hooks

echo "🔒 Setting up pre-commit hooks for secret detection..."
echo ""

# Check if pre-commit is installed
if ! command -v pre-commit &> /dev/null; then
    echo "📦 Installing pre-commit..."
    sudo apt install -y pre-commit || {
        echo "❌ Error: Could not install pre-commit via apt"
        echo "   Please install manually: sudo apt install pre-commit"
        exit 1
    }
fi

# Install the git hooks
echo "🪝 Installing pre-commit git hooks..."
pre-commit install

# Check if detect-secrets is installed
if ! command -v detect-secrets &> /dev/null; then
    echo "📦 Installing detect-secrets..."
    python3 -m pip install --break-system-packages detect-secrets || {
        echo "⚠️  Warning: Could not install detect-secrets"
        echo "   Trying with --user flag..."
        python3 -m pip install --user detect-secrets
    }

    # Add to PATH if not already there
    if [[ ":$PATH:" != *":$HOME/.local/bin:"* ]]; then
        echo "📝 Adding ~/.local/bin to PATH..."
        echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc
        echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.zshrc 2>/dev/null || true
        export PATH="$HOME/.local/bin:$PATH"
    fi
fi

# Create initial baseline if it doesn't exist
if [ ! -f .secrets.baseline ]; then
    echo "📝 Creating initial secrets baseline..."
    detect-secrets scan > .secrets.baseline 2>/dev/null || {
        echo "⚠️  Warning: Could not create secrets baseline"
        echo "   Creating empty baseline..."
        echo "{}" > .secrets.baseline
    }
fi

echo ""
echo "✅ Pre-commit hooks setup complete!"
echo ""
echo "📋 What happens now:"
echo "   • Hooks will run automatically on 'git commit'"
echo "   • They check for secrets, AWS keys, private keys, etc."
echo "   • Large files and merge conflicts are detected"
echo ""
echo "🧪 Test the setup:"
echo "   pre-commit run --all-files"
echo ""
echo "📚 More info: See SECURITY.md for full documentation"
echo ""
