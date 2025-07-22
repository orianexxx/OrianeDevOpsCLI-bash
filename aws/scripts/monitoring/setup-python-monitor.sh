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
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../../.." > /dev/null && pwd)"
AWS_CLI_DIR="${PROJECT_ROOT}/aws"
MONITOR_DIR="${PROJECT_ROOT}/aws-service-monitor"
VENV_NAME="python-monitor-env"
PYTHON_CMD="python3"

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
Python Monitor Setup Script for OrianeDevOpsCLI-bash

Usage: $0 [OPTIONS]

Options:
    --venv-name NAME     Set virtual environment name (default: python-monitor-env)
    --python-cmd CMD     Set python command (default: python3)
    --skip-venv         Skip virtual environment creation
    --skip-deps         Skip dependency installation  
    --skip-symlinks     Skip symlink creation
    --skip-validation   Skip AWS validation
    --force             Force reinstallation of dependencies
    --help              Show this help message

Examples:
    $0                               # Standard setup
    $0 --venv-name my-env           # Custom virtual environment name
    $0 --skip-venv                  # Skip virtual environment setup
    $0 --force                      # Force reinstallation

EOF
}

# Check if Python is installed
check_python() {
    print_section "Checking Python Installation"
    
    if ! command -v $PYTHON_CMD &> /dev/null; then
        print_error "$PYTHON_CMD is not installed or not in PATH"
        print_status "Please install Python 3.8 or higher"
        exit 1
    fi
    
    PYTHON_VER=$($PYTHON_CMD --version 2>&1 | cut -d' ' -f2 | cut -d'.' -f1-2)
    print_status "Python version: $PYTHON_VER"
    
    # Check if python version is 3.8+
    if python3 -c "import sys; exit(0 if sys.version_info >= (3, 8) else 1)"; then
        print_status "Python version is compatible"
    else
        print_error "Python 3.8+ is required. Current version: $PYTHON_VER"
        exit 1
    fi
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

# Check if required tools are installed
check_required_tools() {
    print_section "Checking Required Tools"
    
    # Check jq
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
    
    # Check curl
    if ! command -v curl &> /dev/null; then
        print_error "curl is not installed. Please install curl."
        exit 1
    else
        print_status "curl is installed"
    fi
}

# Create virtual environment
create_virtual_environment() {
    print_section "Setting up Python Virtual Environment"
    
    if [ "$SKIP_VENV" = true ]; then
        print_warning "Skipping virtual environment creation"
        return 0
    fi
    
    cd "$AWS_CLI_DIR"
    
    # Remove existing virtual environment if forcing
    if [ "$FORCE_INSTALL" = true ] && [ -d "$VENV_NAME" ]; then
        print_warning "Removing existing virtual environment"
        rm -rf "$VENV_NAME"
    fi
    
    # Create virtual environment if it doesn't exist
    if [ ! -d "$VENV_NAME" ]; then
        print_status "Creating virtual environment: $VENV_NAME"
        $PYTHON_CMD -m venv "$VENV_NAME"
        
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
    
    cd "$AWS_CLI_DIR"
    
    # Activate virtual environment if not skipped
    if [ "$SKIP_VENV" = false ]; then
        source "$VENV_NAME/bin/activate"
    fi
    
    # Create requirements.txt if it doesn't exist
    if [ ! -f "requirements.txt" ]; then
        print_status "Creating requirements.txt"
        cat > requirements.txt << EOF
boto3>=1.20.0
botocore>=1.23.0
requests>=2.25.0
python-dotenv>=0.19.0
# Core AWS SDK dependencies for monitoring
# All other dependencies are built-in Python modules
EOF
    fi
    
    # Install dependencies
    print_status "Installing requirements from requirements.txt"
    
    if [ "$FORCE_INSTALL" = true ]; then
        pip install --force-reinstall -r requirements.txt
    else
        pip install -r requirements.txt
    fi
    
    # Verify installation
    print_status "Verifying boto3 installation"
    if python3 -c "import boto3; print(f'boto3 version: {boto3.__version__}')" 2>/dev/null; then
        print_status "boto3 successfully installed"
    else
        print_error "Failed to verify boto3 installation"
        exit 1
    fi
    
    # Verify requests installation
    if python3 -c "import requests; print(f'requests version: {requests.__version__}')" 2>/dev/null; then
        print_status "requests successfully installed"
    else
        print_error "Failed to verify requests installation"
        exit 1
    fi
    
    print_status "Dependencies installation completed"
}

# Create symlinks to Python monitoring system
create_symlinks() {
    print_section "Creating Symlinks to Python Monitoring System"
    
    if [ "$SKIP_SYMLINKS" = true ]; then
        print_warning "Skipping symlink creation"
        return 0
    fi
    
    cd "$AWS_CLI_DIR"
    
    # Create symlinks directory if it doesn't exist
    mkdir -p "monitoring"
    
    # Create symlinks to the main monitoring components
    if [ -d "$MONITOR_DIR" ]; then
        print_status "Creating symlinks to AWS service monitor"
        
        # Symlink to main monitoring script
        if [ -f "$MONITOR_DIR/main.py" ]; then
            ln -sf "$MONITOR_DIR/main.py" "monitoring/aws-monitor.py"
            print_status "Created symlink: monitoring/aws-monitor.py -> $MONITOR_DIR/main.py"
        fi
        
        # Symlink to run monitor script
        if [ -f "$MONITOR_DIR/run_monitor.sh" ]; then
            ln -sf "$MONITOR_DIR/run_monitor.sh" "monitoring/run-aws-monitor.sh"
            chmod +x "monitoring/run-aws-monitor.sh"
            print_status "Created symlink: monitoring/run-aws-monitor.sh -> $MONITOR_DIR/run_monitor.sh"
        fi
        
        # Symlink to setup script
        if [ -f "$MONITOR_DIR/setup.sh" ]; then
            ln -sf "$MONITOR_DIR/setup.sh" "monitoring/setup-aws-monitor.sh"
            chmod +x "monitoring/setup-aws-monitor.sh"
            print_status "Created symlink: monitoring/setup-aws-monitor.sh -> $MONITOR_DIR/setup.sh"
        fi
        
        # Symlink to monitors directory
        if [ -d "$MONITOR_DIR/monitors" ]; then
            ln -sf "$MONITOR_DIR/monitors" "monitoring/service-monitors"
            print_status "Created symlink: monitoring/service-monitors -> $MONITOR_DIR/monitors"
        fi
        
        # Symlink to reports directory
        if [ -d "$MONITOR_DIR/reports" ] || mkdir -p "$MONITOR_DIR/reports"; then
            ln -sf "$MONITOR_DIR/reports" "monitoring/reports"
            print_status "Created symlink: monitoring/reports -> $MONITOR_DIR/reports"
        fi
        
        # Symlink to config
        if [ -f "$MONITOR_DIR/config.py" ]; then
            ln -sf "$MONITOR_DIR/config.py" "monitoring/monitor-config.py"
            print_status "Created symlink: monitoring/monitor-config.py -> $MONITOR_DIR/config.py"
        fi
        
    else
        print_warning "AWS service monitor directory not found at $MONITOR_DIR"
        print_warning "Skipping symlink creation"
    fi
    
    print_status "Symlinks creation completed"
}

# Load and validate .env configuration
load_env_config() {
    print_section "Loading Environment Configuration"
    
    # Load from project root .env file
    if [ -f "$PROJECT_ROOT/.env" ]; then
        print_status "Loading configuration from $PROJECT_ROOT/.env"
        set -a
        source "$PROJECT_ROOT/.env"
        set +a
        
        # Export AWS variables if they're set
        [ -n "${AWS_REGION:-}" ] && export AWS_REGION
        [ -n "${AWS_PROFILE:-}" ] && export AWS_PROFILE
        [ -n "${AWS_ACCESS_KEY_ID:-}" ] && export AWS_ACCESS_KEY_ID
        [ -n "${AWS_SECRET_ACCESS_KEY:-}" ] && export AWS_SECRET_ACCESS_KEY
        [ -n "${AWS_SESSION_TOKEN:-}" ] && export AWS_SESSION_TOKEN
        
        print_status "Environment configuration loaded successfully"
    else
        print_warning ".env file not found at $PROJECT_ROOT/.env"
        print_warning "Creating basic .env configuration"
        
        cat > "$PROJECT_ROOT/.env" << EOF
# AWS Configuration
AWS_REGION=us-east-1
AWS_PROFILE=default
# AWS_ACCESS_KEY_ID=your_access_key
# AWS_SECRET_ACCESS_KEY=your_secret_key
# AWS_SESSION_TOKEN=your_session_token

# Monitoring Configuration
OUTPUT_FORMAT=json
LOG_LEVEL=INFO
MONITORING_INTERVAL=300
MAX_RETRIES=3
TIMEOUT=30

# Python Monitor Configuration
PYTHON_MONITOR_VENV=$VENV_NAME
PYTHON_MONITOR_PATH=$AWS_CLI_DIR/monitoring
EOF
        print_status "Created basic .env configuration"
    fi
}

# Validate AWS credentials and connectivity
validate_aws_connection() {
    print_section "Validating AWS Credentials and Connectivity"
    
    if [ "$SKIP_VALIDATION" = true ]; then
        print_warning "Skipping AWS validation"
        return 0
    fi
    
    # Load environment configuration
    load_env_config
    
    print_status "Testing AWS connection..."
    
    # Test AWS CLI connectivity
    if aws sts get-caller-identity > /dev/null 2>&1; then
        print_status "AWS CLI connection successful"
        CALLER_INFO=$(aws sts get-caller-identity 2>/dev/null)
        echo "  Account: $(echo "$CALLER_INFO" | jq -r '.Account // "Unknown"')"
        echo "  User/Role: $(echo "$CALLER_INFO" | jq -r '.Arn // "Unknown"')"
        echo "  Region: ${AWS_REGION:-$(aws configure get region)}"
    else
        print_warning "AWS CLI connection failed"
        print_warning "Please configure your AWS credentials:"
        echo "  1. Run: aws configure"
        echo "  2. Or set AWS_PROFILE in .env"
        echo "  3. Or set AWS_ACCESS_KEY_ID and AWS_SECRET_ACCESS_KEY in .env"
    fi
    
    # Test Python boto3 connectivity if virtual environment is available
    if [ "$SKIP_VENV" = false ] && [ -d "$AWS_CLI_DIR/$VENV_NAME" ]; then
        cd "$AWS_CLI_DIR"
        source "$VENV_NAME/bin/activate"
        
        print_status "Testing Python boto3 connection..."
        if python3 -c "
import boto3
import sys
try:
    session = boto3.Session()
    sts = session.client('sts')
    identity = sts.get_caller_identity()
    print(f'  Python boto3 connection successful')
    print(f'  Account: {identity.get(\"Account\", \"Unknown\")}')
    sys.exit(0)
except Exception as e:
    print(f'  Python boto3 connection failed: {e}')
    sys.exit(1)
" 2>/dev/null; then
            print_status "Python boto3 connectivity validated"
        else
            print_warning "Python boto3 connectivity test failed"
            print_warning "AWS credentials may need to be configured"
        fi
    fi
}

# Create activation script
create_activation_script() {
    print_section "Creating Activation Script"
    
    cd "$AWS_CLI_DIR"
    
    if [ "$SKIP_VENV" = false ]; then
        cat > activate-python-monitor.sh << EOF
#!/bin/bash
# Python Monitor Environment Activation Script for OrianeDevOpsCLI-bash
# Usage: source activate-python-monitor.sh

SCRIPT_DIR="\$(cd "\$(dirname "\${BASH_SOURCE[0]}")" > /dev/null && pwd)"
PROJECT_ROOT="\$(cd "\${SCRIPT_DIR}/.." > /dev/null && pwd)"

# Colors for output
GREEN='\033[0;32m'
RED='\033[0;31m'
NC='\033[0m' # No Color

if [ -d "\$SCRIPT_DIR/$VENV_NAME" ]; then
    echo -e "\${GREEN}[INFO]\${NC} Activating Python monitor virtual environment: $VENV_NAME"
    source "\$SCRIPT_DIR/$VENV_NAME/bin/activate"
    echo -e "\${GREEN}[INFO]\${NC} Virtual environment activated successfully"
else
    echo -e "\${RED}[ERROR]\${NC} Virtual environment '$VENV_NAME' not found"
    echo -e "\${RED}[ERROR]\${NC} Run ./scripts/monitoring/setup-python-monitor.sh to create the environment"
    return 1
fi

# Load environment variables from project root
if [ -f "\$PROJECT_ROOT/.env" ]; then
    set -a
    source "\$PROJECT_ROOT/.env"
    set +a
    echo -e "\${GREEN}[INFO]\${NC} Environment variables loaded from \$PROJECT_ROOT/.env"
fi

# Set additional Python monitor environment variables
export PYTHON_MONITOR_ACTIVE=true
export PYTHON_MONITOR_PATH="\$SCRIPT_DIR/monitoring"
export PYTHONPATH="\$PYTHONPATH:\$PROJECT_ROOT/aws-service-monitor"

echo -e "\${GREEN}[INFO]\${NC} Python monitor environment ready!"
echo "  Virtual environment: $VENV_NAME"
echo "  Monitor path: \$PYTHON_MONITOR_PATH"
echo "  AWS Region: \${AWS_REGION:-default}"
echo ""
echo "Available commands:"
echo "  ./monitoring/run-aws-monitor.sh all                 # Run all monitors"
echo "  ./monitoring/run-aws-monitor.sh service lambda      # Run specific service"
echo "  python3 ./monitoring/aws-monitor.py --help          # Direct Python access"
EOF
        chmod +x activate-python-monitor.sh
        print_status "Created activation script: activate-python-monitor.sh"
        print_status "Use 'source activate-python-monitor.sh' to activate the environment"
    fi
}

# Create monitoring wrapper script
create_monitoring_wrapper() {
    print_section "Creating Monitoring Wrapper Script"
    
    cd "$AWS_CLI_DIR"
    
    cat > scripts/monitoring/python-monitor.sh << 'EOF'
#!/bin/bash
#
# Python Monitor Wrapper Script for OrianeDevOpsCLI-bash
# Provides easy access to Python-based AWS monitoring tools
#

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" > /dev/null && pwd)"
AWS_DIR="$(cd "${SCRIPT_DIR}/../.." > /dev/null && pwd)"
PROJECT_ROOT="$(cd "${AWS_DIR}/.." > /dev/null && pwd)"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Function to show usage
usage() {
    cat << EOF
Python Monitor Wrapper Script for OrianeDevOpsCLI-bash

Usage: $0 [COMMAND] [OPTIONS]

Commands:
    setup               Run initial setup
    activate            Show activation instructions
    run [SERVICE]       Run monitoring (all services or specific)
    status             Show monitor status
    help               Show this help

Examples:
    $0 setup                    # Initial setup
    $0 run                      # Run all monitors
    $0 run lambda              # Run Lambda monitor only
    $0 status                  # Check status

EOF
}

# Check if Python monitor is set up
check_setup() {
    if [ ! -d "$AWS_DIR/python-monitor-env" ]; then
        log_error "Python monitor environment not found"
        log_info "Run: $0 setup"
        return 1
    fi
    return 0
}

# Activate environment and run command
run_with_env() {
    cd "$AWS_DIR"
    
    if [ ! -f "activate-python-monitor.sh" ]; then
        log_error "Activation script not found. Run setup first."
        return 1
    fi
    
    # Source the activation script
    source activate-python-monitor.sh
    
    # Run the command
    "$@"
}

# Main function
main() {
    case "${1:-help}" in
        setup)
            log_info "Running Python monitor setup..."
            "$SCRIPT_DIR/setup-python-monitor.sh" "${@:2}"
            ;;
        activate)
            log_info "To activate the Python monitor environment, run:"
            echo "  cd $AWS_DIR"
            echo "  source activate-python-monitor.sh"
            ;;
        run)
            if ! check_setup; then
                exit 1
            fi
            
            SERVICE="${2:-all}"
            log_info "Running Python monitor for: $SERVICE"
            
            if [ "$SERVICE" = "all" ]; then
                run_with_env ./monitoring/run-aws-monitor.sh all "${@:3}"
            else
                run_with_env ./monitoring/run-aws-monitor.sh service "$SERVICE" "${@:3}"
            fi
            ;;
        status)
            if check_setup; then
                log_success "Python monitor environment is set up"
                if [ -f "$AWS_DIR/activate-python-monitor.sh" ]; then
                    log_success "Activation script available"
                fi
                if [ -d "$AWS_DIR/monitoring" ]; then
                    log_success "Monitor symlinks available"
                fi
            else
                log_warning "Python monitor environment needs setup"
            fi
            ;;
        help|--help|-h)
            usage
            ;;
        *)
            log_error "Unknown command: ${1:-}"
            usage
            exit 1
            ;;
    esac
}

main "$@"
EOF
    
    chmod +x scripts/monitoring/python-monitor.sh
    print_status "Created monitoring wrapper script: scripts/monitoring/python-monitor.sh"
}

# Parse command line arguments
parse_arguments() {
    SKIP_VENV=false
    SKIP_DEPS=false
    SKIP_SYMLINKS=false
    SKIP_VALIDATION=false
    FORCE_INSTALL=false
    
    while [[ $# -gt 0 ]]; do
        case $1 in
            --venv-name)
                VENV_NAME="$2"
                shift 2
                ;;
            --python-cmd)
                PYTHON_CMD="$2"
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
            --skip-symlinks)
                SKIP_SYMLINKS=true
                shift
                ;;
            --skip-validation)
                SKIP_VALIDATION=true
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

# Main setup function
main() {
    print_section "Python Monitor Setup for OrianeDevOpsCLI-bash"
    print_status "Starting setup process..."
    
    # Parse command line arguments
    parse_arguments "$@"
    
    # System checks
    check_python
    check_aws_cli
    check_required_tools
    
    # Python environment setup
    create_virtual_environment
    install_dependencies
    
    # Integration setup
    create_symlinks
    load_env_config
    validate_aws_connection
    
    # Helper scripts
    create_activation_script
    create_monitoring_wrapper
    
    print_section "Setup Complete"
    print_status "Python Monitor setup completed successfully!"
    print_status ""
    print_status "Next steps:"
    
    if [ "$SKIP_VENV" = false ]; then
        print_status "  1. Activate the environment:"
        print_status "     cd $AWS_CLI_DIR"
        print_status "     source activate-python-monitor.sh"
    fi
    
    print_status "  2. Use the wrapper script:"
    print_status "     $AWS_CLI_DIR/scripts/monitoring/python-monitor.sh run"
    print_status ""
    print_status "  3. Or use direct commands:"
    print_status "     ./monitoring/run-aws-monitor.sh all"
    print_status "     ./monitoring/run-aws-monitor.sh service lambda"
    print_status ""
    print_status "  4. Update AWS credentials in $PROJECT_ROOT/.env if needed"
    print_status ""
    print_status "For help: ./scripts/monitoring/python-monitor.sh help"
}

main "$@"
