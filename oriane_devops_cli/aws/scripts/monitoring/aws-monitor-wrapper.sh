#!/bin/bash
#
# AWS Monitor Wrapper Script
# Provides a consistent interface to call the Python monitoring system
#
# This script:
# - Checks for Python3 and required dependencies
# - Activates the Python virtual environment if present
# - Provides a consistent interface to call the Python monitoring system
# - Handles argument translation between bash CLI and Python orchestrator
# - Maintains compatibility with existing .env configuration loading
#

set -euo pipefail

# Script configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" &> /dev/null && pwd)"
PROJECT_ROOT="${SCRIPT_DIR}/../../../aws-service-monitor"
PYTHON_CMD="python3"
VENV_NAME="aws-monitor-env"
MAIN_SCRIPT="${PROJECT_ROOT}/main.py"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging functions
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1" >&2
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1" >&2
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1" >&2
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1" >&2
}

log_debug() {
    if [[ "${DEBUG:-false}" == "true" ]]; then
        echo -e "${BLUE}[DEBUG]${NC} $1" >&2
    fi
}

# Function to show usage
show_usage() {
    cat << 'EOF'
AWS Monitor Wrapper Script

Usage: aws-monitor-wrapper.sh [COMMAND] [OPTIONS]

Commands:
    all                    Run all monitors (default)
    service SERVICE        Run specific service monitor(s)
    quick                  Run quick monitoring (essential services only)
    full                   Run full monitoring with all metrics
    list                   List available services
    status                 Show system status and dependencies
    help                   Show this help message

Options:
    --regions REGIONS      Comma-separated list of AWS regions
    --profile PROFILE      AWS profile to use
    --parallel             Run monitors in parallel (default)
    --sequential           Run monitors sequentially
    --output-dir DIR       Output directory for reports
    --output-format FORMAT Output format: json, csv, html, or all (default: all)
    --log-level LEVEL      Log level: DEBUG, INFO, WARNING, ERROR, CRITICAL
    --include-metrics      Include CloudWatch metrics in monitoring
    --no-metrics           Exclude CloudWatch metrics
    --dry-run             Show what would be executed without running
    --debug               Enable debug output

Environment Variables:
    AWS_PROFILE           Default AWS profile
    AWS_REGION            Default AWS region
    OUTPUT_FORMAT         Default output format
    LOG_LEVEL             Default log level
    DEBUG                 Enable debug mode

Examples:
    aws-monitor-wrapper.sh all
    aws-monitor-wrapper.sh service lambda
    aws-monitor-wrapper.sh service "lambda,ec2,rds"
    aws-monitor-wrapper.sh quick --regions us-east-1
    aws-monitor-wrapper.sh full --parallel --output-format html
    aws-monitor-wrapper.sh all --profile dev --output-dir /tmp/reports

EOF
}

# Function to check Python3 availability
check_python() {
    log_debug "Checking Python3 availability"
    
    if ! command -v "$PYTHON_CMD" &> /dev/null; then
        log_error "Python3 is not installed or not in PATH"
        log_error "Please install Python 3.8 or higher"
        return 1
    fi
    
    # Check Python version
    local python_version
    python_version=$($PYTHON_CMD --version 2>&1 | cut -d' ' -f2 | cut -d'.' -f1-2)
    log_debug "Found Python version: $python_version"
    
    # Verify minimum version (3.8+)
    if ! $PYTHON_CMD -c "import sys; exit(0 if sys.version_info >= (3, 8) else 1)" 2>/dev/null; then
        log_error "Python 3.8+ is required. Current version: $python_version"
        return 1
    fi
    
    log_debug "Python3 check passed"
    return 0
}

# Function to check and activate virtual environment
activate_virtual_environment() {
    log_debug "Checking for virtual environment"
    
    local venv_path="${PROJECT_ROOT}/${VENV_NAME}"
    
    if [[ -d "$venv_path" ]]; then
        log_debug "Activating virtual environment: $VENV_NAME"
        # shellcheck source=/dev/null
        source "${venv_path}/bin/activate"
        log_debug "Virtual environment activated successfully"
        return 0
    else
        log_warning "Virtual environment not found: $venv_path"
        log_warning "Continuing with system Python"
        return 0
    fi
}

# Function to check required Python dependencies
check_dependencies() {
    log_debug "Checking Python dependencies"
    
    # Check boto3
    if ! $PYTHON_CMD -c "import boto3" &> /dev/null; then
        log_error "boto3 is not installed"
        log_error "Please run: pip install boto3"
        log_error "Or run the setup script: ${PROJECT_ROOT}/setup.sh"
        return 1
    fi
    
    # Check botocore
    if ! $PYTHON_CMD -c "import botocore" &> /dev/null; then
        log_error "botocore is not installed"
        log_error "Please run: pip install botocore"
        return 1
    fi
    
    log_debug "Python dependencies check passed"
    return 0
}

# Function to load environment configuration
load_environment_config() {
    log_debug "Loading environment configuration"
    
    # Possible .env file locations in order of preference
    local env_files=(
        "${PROJECT_ROOT}/config/.env"
        "${PROJECT_ROOT}/.env"
        "${SCRIPT_DIR}/../../../.env"
    )
    
    local env_loaded=false
    
    for env_file in "${env_files[@]}"; do
        if [[ -f "$env_file" ]]; then
            log_debug "Loading environment from: $env_file"
            # shellcheck source=/dev/null
            set -a
            source "$env_file"
            set +a
            env_loaded=true
            break
        fi
    done
    
    if [[ "$env_loaded" == "false" ]]; then
        log_warning "No .env configuration file found"
        log_warning "Using default settings"
    else
        log_debug "Environment configuration loaded successfully"
    fi
}

# Function to validate project structure
validate_project_structure() {
    log_debug "Validating project structure"
    
    if [[ ! -d "$PROJECT_ROOT" ]]; then
        log_error "Project root directory not found: $PROJECT_ROOT"
        return 1
    fi
    
    if [[ ! -f "$MAIN_SCRIPT" ]]; then
        log_error "Main Python script not found: $MAIN_SCRIPT"
        log_error "Please ensure the aws-service-monitor project is properly installed"
        return 1
    fi
    
    log_debug "Project structure validation passed"
    return 0
}

# Function to translate bash CLI arguments to Python arguments
translate_arguments() {
    local command="$1"
    shift
    local args=("$@")
    local python_args=()
    
    log_debug "Translating arguments for command: $command"
    
    # Handle command-specific logic
    case "$command" in
        "all")
            # No specific service argument needed
            ;;
        "service")
            # Service argument should be next
            if [[ ${#args[@]} -gt 0 && ! ${args[0]} =~ ^-- ]]; then
                python_args+=(--service "${args[0]}")
                args=("${args[@]:1}")  # Remove first argument
            else
                log_error "Service command requires a service name"
                log_error "Usage: aws-monitor-wrapper.sh service SERVICE_NAME"
                return 1
            fi
            ;;
        "quick")
            # Predefined quick services
            python_args+=(--service "lambda,ec2,rds")
            ;;
        "full")
            # Full monitoring with metrics
            python_args+=(--include-metrics --parallel)
            ;;
    esac
    
    # Process remaining arguments
    local i=0
    while [[ $i -lt ${#args[@]} ]]; do
        case "${args[i]}" in
            --regions)
                if [[ $((i + 1)) -lt ${#args[@]} ]]; then
                    python_args+=(--regions "${args[$((i + 1))]}")
                    ((i += 2))
                else
                    log_error "--regions requires a value"
                    return 1
                fi
                ;;
            --profile)
                if [[ $((i + 1)) -lt ${#args[@]} ]]; then
                    python_args+=(--profile "${args[$((i + 1))]}")
                    ((i += 2))
                else
                    log_error "--profile requires a value"
                    return 1
                fi
                ;;
            --parallel)
                python_args+=(--parallel)
                ((i += 1))
                ;;
            --sequential)
                python_args+=(--sequential)
                ((i += 1))
                ;;
            --output-dir)
                if [[ $((i + 1)) -lt ${#args[@]} ]]; then
                    python_args+=(--output-dir "${args[$((i + 1))]}")
                    ((i += 2))
                else
                    log_error "--output-dir requires a value"
                    return 1
                fi
                ;;
            --output-format)
                if [[ $((i + 1)) -lt ${#args[@]} ]]; then
                    python_args+=(--output-format "${args[$((i + 1))]}")
                    ((i += 2))
                else
                    log_error "--output-format requires a value"
                    return 1
                fi
                ;;
            --log-level)
                if [[ $((i + 1)) -lt ${#args[@]} ]]; then
                    python_args+=(--log-level "${args[$((i + 1))]}")
                    ((i += 2))
                else
                    log_error "--log-level requires a value"
                    return 1
                fi
                ;;
            --include-metrics)
                python_args+=(--include-metrics)
                ((i += 1))
                ;;
            --no-metrics)
                # Skip metrics flag for Python
                ((i += 1))
                ;;
            --dry-run)
                # Handle dry run in wrapper, not passed to Python
                DRY_RUN=true
                ((i += 1))
                ;;
            --debug)
                DEBUG=true
                python_args+=(--log-level DEBUG)
                ((i += 1))
                ;;
            *)
                log_error "Unknown option: ${args[i]}"
                return 1
                ;;
        esac
    done
    
    # Return translated arguments via global variable
    TRANSLATED_ARGS=("${python_args[@]}")
    log_debug "Translated arguments: ${TRANSLATED_ARGS[*]}"
    return 0
}

# Function to list available services
list_services() {
    log_info "Available monitoring services:"
    cat << 'EOF'

Infrastructure Services:
  - ec2        EC2 instance monitoring
  - rds        RDS database monitoring  
  - s3         S3 bucket monitoring
  - vpc        VPC and networking monitoring
  - route53    Route53 DNS monitoring
  - amplify    Amplify app monitoring
  - iam        IAM resource monitoring

Serverless Services:
  - lambda     Lambda function monitoring
  - batch      AWS Batch compute environment monitoring
  - sqs        SQS queue monitoring

Container Services:
  - ecs        ECS cluster monitoring
  - ecr        ECR repository monitoring
  - eks        EKS cluster monitoring

Database Services:
  - dynamodb   DynamoDB table monitoring
  - aurora_sql Aurora MySQL/PostgreSQL monitoring
  - aurora_nosql Aurora NoSQL monitoring

Application Services:
  - apprunner  App Runner service monitoring

EOF
}

# Function to show system status
show_status() {
    log_info "AWS Monitor Wrapper System Status"
    echo "=================================="
    
    # Python status
    if check_python; then
        local python_version
        python_version=$($PYTHON_CMD --version 2>&1)
        log_success "Python: $python_version"
    else
        log_error "Python: Not available or incompatible version"
    fi
    
    # Virtual environment status
    local venv_path="${PROJECT_ROOT}/${VENV_NAME}"
    if [[ -d "$venv_path" ]]; then
        log_success "Virtual Environment: Available at $venv_path"
    else
        log_warning "Virtual Environment: Not found"
    fi
    
    # Project structure status
    if validate_project_structure; then
        log_success "Project Structure: Valid"
    else
        log_error "Project Structure: Invalid"
    fi
    
    # Dependencies status
    if check_dependencies 2>/dev/null; then
        log_success "Python Dependencies: Available"
        
        # Show boto3 version if available
        local boto3_version
        boto3_version=$($PYTHON_CMD -c "import boto3; print(boto3.__version__)" 2>/dev/null || echo "unknown")
        echo "  - boto3: $boto3_version"
        
        local botocore_version
        botocore_version=$($PYTHON_CMD -c "import botocore; print(botocore.__version__)" 2>/dev/null || echo "unknown")
        echo "  - botocore: $botocore_version"
    else
        log_error "Python Dependencies: Missing"
    fi
    
    # Configuration status
    local env_files=(
        "${PROJECT_ROOT}/config/.env"
        "${PROJECT_ROOT}/.env"
        "${SCRIPT_DIR}/../../../.env"
    )
    
    local config_found=false
    for env_file in "${env_files[@]}"; do
        if [[ -f "$env_file" ]]; then
            log_success "Configuration: Found at $env_file"
            config_found=true
            break
        fi
    done
    
    if [[ "$config_found" == "false" ]]; then
        log_warning "Configuration: No .env file found"
    fi
    
    # AWS CLI status
    if command -v aws &> /dev/null; then
        local aws_version
        aws_version=$(aws --version 2>&1)
        log_success "AWS CLI: $aws_version"
    else
        log_warning "AWS CLI: Not installed"
    fi
    
    echo ""
}

# Function to execute Python monitoring script
execute_monitoring() {
    local python_args=("$@")
    
    log_debug "Changing to project directory: $PROJECT_ROOT"
    cd "$PROJECT_ROOT"
    
    local cmd=("$PYTHON_CMD" "$MAIN_SCRIPT" "${python_args[@]}")
    
    log_info "Executing: ${cmd[*]}"
    
    if [[ "${DRY_RUN:-false}" == "true" ]]; then
        log_warning "DRY RUN - Would execute: ${cmd[*]}"
        return 0
    fi
    
    # Execute the Python monitoring script
    if "${cmd[@]}"; then
        log_success "Monitoring completed successfully"
        return 0
    else
        local exit_code=$?
        if [[ $exit_code -eq 130 ]]; then
            log_warning "Monitoring interrupted by user"
        else
            log_error "Monitoring failed with exit code $exit_code"
        fi
        return $exit_code
    fi
}

# Main function
main() {
    local command="${1:-all}"
    
    # Handle help and special commands first
    case "$command" in
        help|-h|--help)
            show_usage
            exit 0
            ;;
        list)
            list_services
            exit 0
            ;;
        status)
            show_status
            exit 0
            ;;
    esac
    
    # Shift command argument
    if [[ $# -gt 0 ]]; then
        shift
    fi
    
    log_debug "Starting AWS Monitor Wrapper"
    log_debug "Command: $command"
    log_debug "Arguments: $*"
    
    # System validation
    if ! check_python; then
        exit 1
    fi
    
    if ! validate_project_structure; then
        exit 1
    fi
    
    # Load environment configuration
    load_environment_config
    
    # Activate virtual environment if available
    activate_virtual_environment
    
    # Check dependencies
    if ! check_dependencies; then
        exit 1
    fi
    
    # Translate arguments
    local translated_args=()
    if translate_arguments "$command" "$@"; then
        translated_args=("${TRANSLATED_ARGS[@]}")
    else
        exit 1
    fi
    
    # Execute monitoring
    execute_monitoring "${translated_args[@]}"
}

# Initialize global variables
DEBUG=${DEBUG:-false}
DRY_RUN=${DRY_RUN:-false}
TRANSLATED_ARGS=()

# Execute main function
main "$@"
