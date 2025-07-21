#!/bin/bash
#
# Bash script to run AWS Service Monitor with various configurations.
# This script provides convenient commands for different monitoring scenarios.
#

set -euo pipefail

# Script configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" &> /dev/null && pwd)"
PYTHON_CMD="python3"
MAIN_SCRIPT="${SCRIPT_DIR}/main.py"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to print colored output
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

# Function to check if Python and dependencies are available
check_dependencies() {
    log_info "Checking dependencies..."
    
    if ! command -v $PYTHON_CMD &> /dev/null; then
        log_error "$PYTHON_CMD is not installed or not in PATH"
        exit 1
    fi
    
    if [ ! -f "$MAIN_SCRIPT" ]; then
        log_error "Main script not found: $MAIN_SCRIPT"
        log_error "Please run this script from the project root directory"
        exit 1
    fi
    
    # Check and activate virtual environment if available
    if [ -d "aws-monitor-env" ] && [ "$DRY_RUN" != "true" ]; then
        log_info "Activating virtual environment: aws-monitor-env"
        source "aws-monitor-env/bin/activate"
    fi
    
    # Check if boto3 is available
    if [ "$DRY_RUN" != "true" ]; then
        if ! $PYTHON_CMD -c "import boto3" &> /dev/null; then
            log_error "boto3 not found. Run ./setup.sh to install dependencies"
            exit 1
        fi
    fi
    
    # Load environment variables
    if [ -f "config/.env" ]; then
        set -a
        source "config/.env"
        set +a
        log_info "Environment variables loaded"
    fi
    
    log_success "Dependencies check passed"
}

# Function to show usage
usage() {
    cat << EOF
AWS Service Monitor Orchestrator Script

Usage: $0 [COMMAND] [OPTIONS]

Commands:
    all                 Run all monitors (default)
    service SERVICE     Run specific service monitor
    quick              Run quick monitoring (essential services only)
    full               Run full monitoring with metrics
    help               Show this help message

Options:
    --regions REGIONS   Comma-separated list of regions (e.g., us-east-1,eu-west-1)
    --profile PROFILE   AWS profile to use
    --parallel          Run monitors in parallel (default)
    --sequential        Run monitors sequentially
    --output-dir DIR    Output directory for reports (default: reports)
    --format FORMAT     Output format: json, csv, html, or all (default: all)
    --log-level LEVEL   Log level: DEBUG, INFO, WARNING, ERROR, CRITICAL
    --dry-run          Show what would be executed without running

Examples:
    $0 all                                  # Run all monitors
    $0 service lambda                       # Run Lambda monitor only
    $0 service "lambda,ec2"                # Run Lambda and EC2 monitors
    $0 quick --regions us-east-1           # Quick monitoring in us-east-1
    $0 full --parallel --format html       # Full monitoring with HTML report
    $0 all --profile dev --output-dir /tmp # Use dev profile, output to /tmp

EOF
}

# Function to run the orchestrator with given parameters
run_orchestrator() {
    local cmd_args=("$@")
    
    log_info "Running AWS Service Monitor Orchestrator..."
    log_info "Command: $PYTHON_CMD $MAIN_SCRIPT ${cmd_args[*]}"
    
    if [[ "${DRY_RUN:-false}" == "true" ]]; then
        log_warning "DRY RUN - Would execute: $PYTHON_CMD $MAIN_SCRIPT ${cmd_args[*]}"
        return 0
    fi
    
    # Execute the orchestrator
    if $PYTHON_CMD "$MAIN_SCRIPT" "${cmd_args[@]}"; then
        log_success "Monitoring completed successfully"
        return 0
    else
        local exit_code=$?
        if [ $exit_code -eq 130 ]; then
            log_warning "Monitoring interrupted by user"
        else
            log_error "Monitoring failed with exit code $exit_code"
        fi
        return $exit_code
    fi
}

# Parse command line arguments
COMMAND="all"
ORCHESTRATOR_ARGS=()
DRY_RUN=false

while [[ $# -gt 0 ]]; do
    case $1 in
        all|service|quick|full)
            COMMAND="$1"
            shift
            if [[ "$COMMAND" == "service" && $# -gt 0 && ! $1 =~ ^-- ]]; then
                ORCHESTRATOR_ARGS+=("--service" "$1")
                shift
            fi
            ;;
        --regions)
            ORCHESTRATOR_ARGS+=("--regions" "$2")
            shift 2
            ;;
        --profile)
            ORCHESTRATOR_ARGS+=("--profile" "$2")
            shift 2
            ;;
        --parallel)
            ORCHESTRATOR_ARGS+=("--parallel")
            shift
            ;;
        --sequential)
            ORCHESTRATOR_ARGS+=("--sequential")
            shift
            ;;
        --output-dir)
            ORCHESTRATOR_ARGS+=("--output-dir" "$2")
            shift 2
            ;;
        --format)
            ORCHESTRATOR_ARGS+=("--output-format" "$2")
            shift 2
            ;;
        --log-level)
            ORCHESTRATOR_ARGS+=("--log-level" "$2")
            shift 2
            ;;
        --dry-run)
            DRY_RUN=true
            shift
            ;;
        help|-h|--help)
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

# Main execution
main() {
    log_info "AWS Service Monitor Orchestrator Script"
    log_info "========================================"
    
    # Check dependencies
    check_dependencies
    
    case "$COMMAND" in
        all)
            log_info "Running all available monitors"
            run_orchestrator "${ORCHESTRATOR_ARGS[@]}"
            ;;
        service)
            log_info "Running specific service monitors"
            run_orchestrator "${ORCHESTRATOR_ARGS[@]}"
            ;;
        quick)
            log_info "Running quick monitoring (essential services)"
            ORCHESTRATOR_ARGS+=("--service" "lambda,ec2,rds")
            run_orchestrator "${ORCHESTRATOR_ARGS[@]}"
            ;;
        full)
            log_info "Running full monitoring with all metrics"
            ORCHESTRATOR_ARGS+=("--include-metrics" "--parallel")
            run_orchestrator "${ORCHESTRATOR_ARGS[@]}"
            ;;
        *)
            log_error "Unknown command: $COMMAND"
            usage
            exit 1
            ;;
    esac
    
    local exit_code=$?
    
    if [ $exit_code -eq 0 ]; then
        log_success "Script completed successfully"
    else
        log_error "Script completed with errors (exit code: $exit_code)"
    fi
    
    return $exit_code
}

# Run main function
main "$@"
