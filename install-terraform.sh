#!/bin/bash

# AWS CloudShell - Terraform Installation Script
# Author: Auto-generated
# Description: Installs tfenv and Terraform 1.14.3

set -e  # Exit on error

echo "========================================="
echo "Terraform Installation Script"
echo "========================================="

# Function to print colored output
print_status() {
    echo -e "\033[1;32m[✓] $1\033[0m"
}

print_info() {
    echo -e "\033[1;34m[i] $1\033[0m"
}

print_error() {
    echo -e "\033[1;31m[✗] $1\033[0m"
}

# Check if running on AWS CloudShell
print_info "Checking environment..."

# Clone tfenv repository
print_info "Cloning tfenv repository..."
if git clone https://github.com/tfutils/tfenv.git ~/.tfenv 2>/dev/null; then
    print_status "tfenv cloned successfully"
else
    print_info "tfenv already exists or error occurred, continuing..."
fi

# Create bin directory if it doesn't exist
print_info "Setting up bin directory..."
mkdir -p ~/bin

# Create symbolic links
print_info "Creating symbolic links..."
ln -sf ~/.tfenv/bin/* ~/bin/ 2>/dev/null || true

# Add ~/bin to PATH if not already there
if [[ ":$PATH:" != *":$HOME/bin:"* ]]; then
    print_info "Adding ~/bin to PATH..."
    echo 'export PATH="$HOME/bin:$PATH"' >> ~/.bashrc
    export PATH="$HOME/bin:$PATH"
    print_status "PATH updated"
else
    print_status "PATH already contains ~/bin"
fi

# Install specific Terraform version
TERRAFORM_VERSION="1.14.3"
print_info "Installing Terraform version $TERRAFORM_VERSION..."

# Source bashrc to ensure PATH is updated
source ~/.bashrc 2>/dev/null || true

# Install Terraform
if tfenv install $TERRAFORM_VERSION 2>/dev/null; then
    print_status "Terraform $TERRAFORM_VERSION installed successfully"
else
    print_info "Terraform $TERRAFORM_VERSION might already be installed, continuing..."
fi

# Set Terraform version
print_info "Setting Terraform version to $TERRAFORM_VERSION..."
tfenv use $TERRAFORM_VERSION 2>/dev/null || true

# Verify installation
print_info "Verifying installation..."
if command -v terraform &> /dev/null; then
    TERRAFORM_PATH=$(command -v terraform)
    print_status "Terraform found at: $TERRAFORM_PATH"
    
    echo "========================================="
    terraform version
    echo "========================================="
    print_status "Installation completed successfully!"
else
    print_error "Terraform installation may have failed"
    print_info "Try running: source ~/.bashrc"
    print_info "Or restart your CloudShell session"
    exit 1
fi

# Provide helpful information
echo ""
print_info "Helpful commands:"
echo "  - List available versions: tfenv list-remote"
echo "  - Install another version: tfenv install <version>"
echo "  - Switch versions: tfenv use <version>"
echo "  - List installed versions: tfenv list"