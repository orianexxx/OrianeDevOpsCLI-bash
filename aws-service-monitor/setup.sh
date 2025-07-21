#!/bin/bash

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Function to print colored output
print_status() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check if AWS CLI is installed
check_aws_cli() {
    if ! command -v aws &> /dev/null; then
        print_error "AWS CLI is not installed"
        print_status "Please install AWS CLI:"
        echo "  curl 'https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip' -o 'awscliv2.zip'"
        echo "  unzip awscliv2.zip"
        echo "  sudo ./aws/install"
        exit 1
    else
        print_status "AWS CLI is installed: $(aws --version)"
    fi
}

# Check if jq is installed (for JSON parsing)
check_jq() {
    if ! command -v jq &> /dev/null; then
        print_warning "jq is not installed. Installing jq..."
        if command -v apt-get &> /dev/null; then
            sudo apt-get update && sudo apt-get install -y jq
        elif command -v yum &> /dev/null; then
            sudo yum install -y jq
        elif command -v brew &> /dev/null; then
            brew install jq
        else
            print_error "Please install jq manually"
            exit 1
        fi
    else
        print_status "jq is installed: $(jq --version)"
    fi
}

# Check if curl is installed
check_curl() {
    if ! command -v curl &> /dev/null; then
        print_error "curl is not installed. Please install curl."
        exit 1
    else
        print_status "curl is installed"
    fi
}

# Create necessary directories
setup_directories() {
    print_status "Setting up directory structure..."
    
    # Make scripts executable
    chmod +x scripts/*.sh
    chmod +x monitors/*/*.sh 2>/dev/null || true
    
    # Create logs directory if it doesn't exist
    mkdir -p logs
    
    print_status "Directory structure ready"
}

# Validate .env file
validate_env() {
    if [ ! -f "config/.env" ]; then
        print_error ".env file not found in config/ directory"
        exit 1
    fi
    
    print_status "Environment configuration file found"
    
    # Check if AWS credentials are set (not default values)
    source config/.env
    
    if [[ "$AWS_ACCESS_KEY_ID" == "your_access_key_here" ]]; then
        print_warning "Please update AWS_ACCESS_KEY_ID in config/.env"
    fi
    
    if [[ "$AWS_SECRET_ACCESS_KEY" == "your_secret_key_here" ]]; then
        print_warning "Please update AWS_SECRET_ACCESS_KEY in config/.env"
    fi
}

# Test AWS connection
test_aws_connection() {
    print_status "Testing AWS connection..."
    
    # Load environment variables
    source config/.env
    
    # Export AWS credentials for testing
    export AWS_ACCESS_KEY_ID
    export AWS_SECRET_ACCESS_KEY
    export AWS_DEFAULT_REGION
    
    if aws sts get-caller-identity > /dev/null 2>&1; then
        print_status "AWS connection successful"
        aws sts get-caller-identity
    else
        print_warning "AWS connection failed. Please check your credentials in config/.env"
    fi
}

# Main setup function
main() {
    print_status "Starting AWS Service Monitor setup..."
    
    cd "$(dirname "$0")"
    
    check_aws_cli
    check_jq
    check_curl
    setup_directories
    validate_env
    test_aws_connection
    
    print_status "Setup completed successfully!"
    print_status "You can now run: ./scripts/monitor_aws.sh"
}

main "$@"
