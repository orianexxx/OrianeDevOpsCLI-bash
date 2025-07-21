#!/bin/bash

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Script configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" > /dev/null && pwd)"
VENV_NAME="aws-monitor-env"
PYTHON_VERSION="python3"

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

print_section() {
    echo -e "\n${BLUE}[SECTION]${NC} $1"
    echo "======================================="
}

# Function to display help
show_help() {
    cat << EOF
AWS Service Monitor Setup Script

Usage: $0 [OPTIONS]

Options:
    --venv-name NAME     Set virtual environment name (default: aws-monitor-env)
    --python-cmd CMD     Set python command (default: python3)
    --skip-venv         Skip virtual environment creation
    --skip-deps         Skip dependency installation
    --force             Force reinstallation of dependencies
    --help              Show this help message

Examples:
    $0                               # Standard setup
    $0 --venv-name my-env           # Custom virtual environment name
    $0 --skip-venv                  # Skip virtual environment setup
    $0 --force                      # Force reinstallation

EOF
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

# Check Python installation
check_python() {
    print_section "Checking Python Installation"
    
    if ! command -v $PYTHON_VERSION &> /dev/null; then
        print_error "$PYTHON_VERSION is not installed or not in PATH"
        print_status "Please install Python 3.8 or higher"
        exit 1
    fi
    
    PYTHON_VER=$($PYTHON_VERSION --version 2>&1 | cut -d' ' -f2 | cut -d'.' -f1-2)
    print_status "Python version: $PYTHON_VER"
    
    # Check if python version is 3.8+
    if python3 -c "import sys; exit(0 if sys.version_info >= (3, 8) else 1)"; then
        print_status "Python version is compatible"
    else
        print_error "Python 3.8+ is required. Current version: $PYTHON_VER"
        exit 1
    fi
}

# Create virtual environment
create_virtual_environment() {
    print_section "Setting up Virtual Environment"
    
    if [ "$SKIP_VENV" = true ]; then
        print_warning "Skipping virtual environment creation"
        return 0
    fi
    
    # Remove existing virtual environment if forcing
    if [ "$FORCE_INSTALL" = true ] && [ -d "$VENV_NAME" ]; then
        print_warning "Removing existing virtual environment"
        rm -rf "$VENV_NAME"
    fi
    
    # Create virtual environment if it doesn't exist
    if [ ! -d "$VENV_NAME" ]; then
        print_status "Creating virtual environment: $VENV_NAME"
        $PYTHON_VERSION -m venv "$VENV_NAME"
        
        if [ $? -ne 0 ]; then
            print_error "Failed to create virtual environment"
            print_status "Try installing python3-venv: sudo apt-get install python3-venv"
            exit 1
        fi
    else
        print_status "Virtual environment already exists: $VENV_NAME"
    fi
    
    # Activate virtual environment
    print_status "Activating virtual environment"
    source "$VENV_NAME/bin/activate"
    
    # Upgrade pip
    print_status "Upgrading pip"
    pip install --upgrade pip
    
    print_status "Virtual environment setup completed"
}

# Install Python dependencies
install_dependencies() {
    print_section "Installing Python Dependencies"
    
    if [ "$SKIP_DEPS" = true ]; then
        print_warning "Skipping dependency installation"
        return 0
    fi
    
    # Check if requirements.txt exists
    if [ ! -f "requirements.txt" ]; then
        print_error "requirements.txt not found"
        exit 1
    fi
    
    # Install dependencies
    if [ "$SKIP_VENV" = false ]; then
        source "$VENV_NAME/bin/activate"
    fi
    
    print_status "Installing requirements from requirements.txt"
    
    if [ "$FORCE_INSTALL" = true ]; then
        pip install --force-reinstall -r requirements.txt
    else
        pip install -r requirements.txt
    fi
    
    # Verify installation
    print_status "Verifying boto3 installation"
    if python3 -c "import boto3; print(f'boto3 version: {boto3.__version__}')"; then
        print_status "boto3 successfully installed"
    else
        print_error "Failed to verify boto3 installation"
        exit 1
    fi
    
    print_status "Dependencies installation completed"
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

# Parse command line arguments
parse_arguments() {
    SKIP_VENV=false
    SKIP_DEPS=false
    FORCE_INSTALL=false
    
    while [[ $# -gt 0 ]]; do
        case $1 in
            --venv-name)
                VENV_NAME="$2"
                shift 2
                ;;
            --python-cmd)
                PYTHON_VERSION="$2"
                shift 2
                ;;
            --skip-venv)
                SKIP_VENV=true
                shift
                ;;
            --skip-deps)
                SKIP_DEPS=true
                shift
                ;;
            --force)
                FORCE_INSTALL=true
                shift
                ;;
            --help|-h)
                show_help
                exit 0
                ;;
            *)
                print_error "Unknown option: $1"
                show_help
                exit 1
                ;;
        esac
    done
}

# Create activation script
create_activation_script() {
    print_section "Creating Activation Script"
    
    if [ "$SKIP_VENV" = false ]; then
        cat > activate_env.sh << EOF
#!/bin/bash
# AWS Service Monitor Environment Activation Script
# Usage: source activate_env.sh

SCRIPT_DIR="\$(cd "\$(dirname "\${BASH_SOURCE[0]}")" > /dev/null && pwd)"

if [ -d "\$SCRIPT_DIR/$VENV_NAME" ]; then
    echo "Activating virtual environment: $VENV_NAME"
    source "\$SCRIPT_DIR/$VENV_NAME/bin/activate"
    echo "Virtual environment activated successfully"
else
    echo "Error: Virtual environment '$VENV_NAME' not found"
    echo "Run ./setup.sh to create the environment"
    return 1
fi

# Load environment variables
if [ -f "\$SCRIPT_DIR/config/.env" ]; then
    set -a
    source "\$SCRIPT_DIR/config/.env"
    set +a
    echo "Environment variables loaded"
fi
EOF
        chmod +x activate_env.sh
        print_status "Created activation script: activate_env.sh"
        print_status "Use 'source activate_env.sh' to activate the environment"
    fi
}

# Main setup function
main() {
    print_section "AWS Service Monitor Setup"
    print_status "Starting setup process..."
    
    # Change to script directory
    cd "$(dirname "$0")"
    
    # Parse command line arguments
    parse_arguments "$@"
    
    # System checks
    check_python
    check_aws_cli
    check_jq
    check_curl
    
    # Python environment setup
    create_virtual_environment
    install_dependencies
    
    # Project setup
    setup_directories
    validate_env
    create_activation_script
    
    # Final verification
    test_aws_connection
    
    print_section "Setup Complete"
    print_status "Setup completed successfully!"
    print_status ""
    print_status "Next steps:"
    
    if [ "$SKIP_VENV" = false ]; then
        print_status "  1. Activate the environment: source activate_env.sh"
    fi
    
    print_status "  2. Update your AWS credentials in config/.env"
    print_status "  3. Run a monitor: ./run_monitor.sh all"
    print_status "  4. Or run specific service: ./run_monitor.sh service lambda"
    print_status "  5. Generate reports: ./generate_report.sh"
}

main "$@"
