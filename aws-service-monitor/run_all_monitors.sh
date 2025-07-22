#!/bin/bash
#
# Run All AWS Service Monitors Script
# Executes all available AWS service monitors with comprehensive options.
#

set -euo pipefail

# Script configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" > /dev/null && pwd)"
PYTHON_CMD="python3"
MAIN_SCRIPT="${SCRIPT_DIR}/main.py"
VENV_NAME="aws-monitor-env"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Default configuration
DEFAULT_REGIONS="us-east-1"
DEFAULT_OUTPUT_DIR="reports"
DEFAULT_FORMAT="all"
DEFAULT_LOG_LEVEL="INFO"

# Global variables
REGIONS=""
PROFILE=""
OUTPUT_DIR=""
OUTPUT_FORMAT=""
LOG_LEVEL=""
PARALLEL=true
INCLUDE_METRICS=true
DRY_RUN=false
QUIET=false
SERVICES=""

# Function to print colored output
log_info() {
    [ "$QUIET" = false ] && echo -e "${BLUE}[INFO]${NC} $1"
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

log_section() {
    [ "$QUIET" = false ] && echo -e "\n${CYAN}[SECTION]${NC} $1"
    [ "$QUIET" = false ] && echo "=================================================="
}

# Function to show usage
usage() {
    cat << EOF
AWS Service Monitor - Run All Monitors Script

Usage: $0 [OPTIONS]

Options:
    --regions REGIONS        Comma-separated list of AWS regions (default: $DEFAULT_REGIONS)
    --profile PROFILE        AWS profile to use (default: default)
    --output-dir DIR         Output directory for reports (default: $DEFAULT_OUTPUT_DIR)
    --output-format FORMAT   Output format: json, csv, html, or all (default: $DEFAULT_FORMAT)
    --log-level LEVEL        Log level: DEBUG, INFO, WARNING, ERROR, CRITICAL (default: $DEFAULT_LOG_LEVEL)
    --services SERVICES      Specific services to monitor (comma-separated, default: all)
    --sequential            Run monitors sequentially instead of parallel
    --no-metrics            Skip CloudWatch metrics collection
    --dry-run               Show what would be executed without running
    --quiet                 Suppress non-essential output
    --help                  Show this help message

Examples:
    $0                                          # Run all monitors with defaults
    $0 --regions us-east-1,eu-west-1           # Multiple regions
    $0 --services lambda,ec2,ecs               # Specific services only
    $0 --sequential --no-metrics               # Sequential execution, no metrics
    $0 --output-format html --quiet            # HTML output only, quiet mode
    $0 --profile production --dry-run          # Test with production profile

Available Services:
    lambda, ec2, ecs, dynamodb, sqs, vpc, route53, amplify,
    batch, apprunner, aurora_sql, aurora_nosql, ecr

EOF
}

# Function to validate environment
validate_environment() {
    log_section "Environment Validation"
    
    # Check if in project directory
    if [ ! -f "$MAIN_SCRIPT" ]; then
        log_error "Main script not found: $MAIN_SCRIPT"
        log_error "Please run this script from the project root directory"
        exit 1
    fi
    
    # Check virtual environment
    if [ -d "$VENV_NAME" ] && [ "$DRY_RUN" = false ]; then
        log_info "Activating virtual environment: $VENV_NAME"
        source "$VENV_NAME/bin/activate"
    fi
    
    # Check Python and dependencies
    if ! command -v $PYTHON_CMD &> /dev/null; then
        log_error "$PYTHON_CMD is not installed or not in PATH"
        exit 1
    fi
    
    # Check boto3
    if [ "$DRY_RUN" = false ]; then
        if ! $PYTHON_CMD -c "import boto3" &> /dev/null; then
            log_error "boto3 not found. Run ./setup.sh to install dependencies"
            exit 1
        fi
    fi
    
    # Load environment variables
    if [ -f "$SCRIPT_DIR/config/.env" ]; then
        set -a
        source "$SCRIPT_DIR/config/.env"
        set +a
        log_info "Environment variables loaded from config/.env"
    fi
    
    log_success "Environment validation completed"
}

# Function to build command arguments
build_command_args() {
    local args=()
    
    # Add regions if specified
    if [ -n "$REGIONS" ]; then
        args+=(--regions "$REGIONS")
    fi
    
    # Add profile if specified
    if [ -n "$PROFILE" ]; then
        args+=(--profile "$PROFILE")
    fi
    
    # Add output directory
    args+=(--output-dir "${OUTPUT_DIR:-$DEFAULT_OUTPUT_DIR}")
    
    # Add output format
    args+=(--output-format "${OUTPUT_FORMAT:-$DEFAULT_FORMAT}")
    
    # Add log level
    args+=(--log-level "${LOG_LEVEL:-$DEFAULT_LOG_LEVEL}")
    
    # Add execution mode
    if [ "$PARALLEL" = true ]; then
        args+=(--parallel)
    else
        args+=(--sequential)
    fi
    
    # Add metrics flag
    if [ "$INCLUDE_METRICS" = true ]; then
        args+=(--include-metrics)
    fi
    
    # Add specific services if specified
    if [ -n "$SERVICES" ]; then
        args+=(--service "$SERVICES")
    fi
    
    echo "${args[@]}"
}

# Function to display monitoring summary
display_summary() {
    log_section "Monitoring Configuration Summary"
    
    echo "  Regions:          ${REGIONS:-$DEFAULT_REGIONS}"
    echo "  AWS Profile:      ${PROFILE:-default}"
    echo "  Services:         ${SERVICES:-all available}"
    echo "  Output Directory: ${OUTPUT_DIR:-$DEFAULT_OUTPUT_DIR}"
    echo "  Output Format:    ${OUTPUT_FORMAT:-$DEFAULT_FORMAT}"
    echo "  Log Level:        ${LOG_LEVEL:-$DEFAULT_LOG_LEVEL}"
    echo "  Execution Mode:   $([ "$PARALLEL" = true ] && echo "Parallel" || echo "Sequential")"
    echo "  Include Metrics:  $([ "$INCLUDE_METRICS" = true ] && echo "Yes" || echo "No")"
    echo "  Dry Run:          $([ "$DRY_RUN" = true ] && echo "Yes" || echo "No")"
    echo ""
}

# Function to run monitoring
run_monitoring() {
    log_section "Starting AWS Service Monitoring"
    
    local cmd_args=($(build_command_args))
    local full_command="$PYTHON_CMD $MAIN_SCRIPT ${cmd_args[*]}"
    
    log_info "Command: $full_command"
    
    if [ "$DRY_RUN" = true ]; then
        log_warning "DRY RUN - Would execute: $full_command"
        return 0
    fi
    
    # Create output directory
    mkdir -p "${OUTPUT_DIR:-$DEFAULT_OUTPUT_DIR}"
    
    # Execute monitoring
    local start_time=$(date +%s)
    
    if $PYTHON_CMD "$MAIN_SCRIPT" "${cmd_args[@]}"; then
        local end_time=$(date +%s)
        local duration=$((end_time - start_time))
        
        log_success "All monitors completed successfully"
        log_success "Total execution time: ${duration} seconds"
        
        # Show generated reports
        if [ -d "${OUTPUT_DIR:-$DEFAULT_OUTPUT_DIR}" ]; then
            log_info "Generated reports:"
            find "${OUTPUT_DIR:-$DEFAULT_OUTPUT_DIR}" -name "*$(date +%Y%m%d)*" -type f 2>/dev/null | while read -r file; do
                echo "  - $file"
            done
        fi
        
        return 0
    else
        local exit_code=$?
        local end_time=$(date +%s)
        local duration=$((end_time - start_time))
        
        if [ $exit_code -eq 130 ]; then
            log_warning "Monitoring interrupted by user (execution time: ${duration}s)"
        else
            log_error "Monitoring failed with exit code $exit_code (execution time: ${duration}s)"
        fi
        
        return $exit_code
    fi
}

# Function to parse command line arguments
parse_arguments() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --regions)
                REGIONS="$2"
                shift 2
                ;;
            --profile)
                PROFILE="$2"
                shift 2
                ;;
            --output-dir)
                OUTPUT_DIR="$2"
                shift 2
                ;;
            --output-format)
                OUTPUT_FORMAT="$2"
                shift 2
                ;;
            --log-level)
                LOG_LEVEL="$2"
                shift 2
                ;;
            --services)
                SERVICES="$2"
                shift 2
                ;;
            --sequential)
                PARALLEL=false
                shift
                ;;
            --no-metrics)
                INCLUDE_METRICS=false
                shift
                ;;
            --dry-run)
                DRY_RUN=true
                shift
                ;;
            --quiet)
                QUIET=true
                shift
                ;;
            --help|-h)
                usage
                exit 0
                ;;
            *)
                log_error "Unknown option: $1"
                usage
                exit 1
                ;;
        esac
    done
}

# Function to handle interruption
handle_interrupt() {
    log_warning "\nMonitoring interrupted by user"
    exit 130
}

# Main function
main() {
    # Handle interruption gracefully
    trap handle_interrupt INT
    
    log_section "AWS Service Monitor - All Monitors"
    
    # Parse arguments
    parse_arguments "$@"
    
    # Validate environment
    validate_environment
    
    # Display configuration
    display_summary
    
    # Run monitoring
    if run_monitoring; then
        log_success "Script completed successfully"
        exit 0
    else
        local exit_code=$?
        log_error "Script completed with errors"
        exit $exit_code
    fi
}

# Run main function
main "$@"
