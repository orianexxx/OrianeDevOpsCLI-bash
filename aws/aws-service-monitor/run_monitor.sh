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

# Function to print colored output (will be redefined based on mode later)
log_info_basic() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success_basic() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning_basic() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error_basic() {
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
    cat <<EOF
AWS Service Monitor Orchestrator Script

Usage: $0 [COMMAND] [OPTIONS]

Commands:
    all                 Run all monitors (default)
    service SERVICE     Run specific service monitor
    quick              Run quick monitoring (essential services only)
    full               Run full monitoring with metrics
    batch              Run batch monitoring of multiple services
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
    --non-interactive  Run in non-interactive mode for automation
    --json-output      Output results in JSON format for programmatic consumption
    --exit-codes       Enable proper exit codes for CI/CD integration
    --batch-config FILE Configuration file for batch monitoring

Examples:
    # Interactive mode (default)
    $0 all                                  
    
    # Non-interactive mode for automation
    $0 all --non-interactive --exit-codes --json-output
    $0 service lambda --non-interactive --quiet
    
    # Batch monitoring
    $0 batch --services "lambda,ec2,ecs" --non-interactive
    
    # CI/CD integration
    $0 full --parallel --format json --non-interactive --exit-codes --quiet
    $0 all --profile production --non-interactive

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
NON_INTERACTIVE=false
JSON_OUTPUT=false
EXIT_CODES=false
QUIET=false
BATCH_CONFIG=""

# Function to enable quiet mode logging
log_info() {
    if [[ "$QUIET" != "true" ]]; then
        echo -e "${BLUE}[INFO]${NC} $1"
    fi
}

log_success() {
    if [[ "$JSON_OUTPUT" == "true" ]]; then
        echo '{"status":"success","message":"'$1'"}'
    else
        echo -e "${GREEN}[SUCCESS]${NC} $1"
    fi
}

log_warning() {
    if [[ "$JSON_OUTPUT" == "true" ]]; then
        echo '{"status":"warning","message":"'$1'"}'
    else
        echo -e "${YELLOW}[WARNING]${NC} $1"
    fi
}

log_error() {
    if [[ "$JSON_OUTPUT" == "true" ]]; then
        echo '{"status":"error","message":"'$1'"}' >&2
    else
        echo -e "${RED}[ERROR]${NC} $1" >&2
    fi
}

while [[ $# -gt 0 ]]; do
    case $1 in
        all|service|quick|full|batch)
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
        --services)
            ORCHESTRATOR_ARGS+=("--service" "$2")
            shift 2
            ;;
        --dry-run)
            DRY_RUN=true
            shift
            ;;
        --non-interactive)
            NON_INTERACTIVE=true
            shift
            ;;
        --json-output)
            JSON_OUTPUT=true
            ORCHESTRATOR_ARGS+=("--output-format" "json")
            shift
            ;;
        --exit-codes)
            EXIT_CODES=true
            shift
            ;;
        --quiet)
            QUIET=true
            ORCHESTRATOR_ARGS+=("--quiet")
            shift
            ;;
        --batch-config)
            BATCH_CONFIG="$2"
            shift 2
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

# Function to handle batch monitoring
run_batch_monitoring() {
    local services="$1"
    local config_file="$2"
    
    if [[ -n "$config_file" && -f "$config_file" ]]; then
        log_info "Loading batch configuration from: $config_file"
        # Load services from configuration file
        if command -v jq >/dev/null 2>&1; then
            local batch_services
            batch_services=$(jq -r '.services // empty' "$config_file" 2>/dev/null)
            if [[ -n "$batch_services" ]]; then
                services="$batch_services"
            fi
            
            # Load other configurations
            local batch_regions
            batch_regions=$(jq -r '.regions // empty' "$config_file" 2>/dev/null)
            if [[ -n "$batch_regions" ]]; then
                ORCHESTRATOR_ARGS+=("--regions" "$batch_regions")
            fi
            
            local batch_profile
            batch_profile=$(jq -r '.profile // empty' "$config_file" 2>/dev/null)
            if [[ -n "$batch_profile" ]]; then
                ORCHESTRATOR_ARGS+=("--profile" "$batch_profile")
            fi
        else
            log_warning "jq not available, cannot parse JSON config file"
        fi
    fi
    
    if [[ -n "$services" ]]; then
        ORCHESTRATOR_ARGS+=("--service" "$services")
    fi
    
    log_info "Running batch monitoring for services: ${services:-all}"
    run_orchestrator "${ORCHESTRATOR_ARGS[@]}"
}

# Function to handle exit codes based on monitoring results
handle_exit_codes() {
    local exit_code=$1
    local results_file="$2"
    
    if [[ "$EXIT_CODES" != "true" ]]; then
        return $exit_code
    fi
    
    # Enhanced exit code handling for CI/CD integration
    case $exit_code in
        0)
            if [[ -n "$results_file" && -f "$results_file" && "$JSON_OUTPUT" == "true" ]]; then
                # Check if there are any warnings or partial failures
                if command -v jq >/dev/null 2>&1; then
                    local warning_count
                    warning_count=$(jq -r '.summary.warnings // 0' "$results_file" 2>/dev/null || echo "0")
                    if [[ "$warning_count" -gt 0 ]]; then
                        log_warning "Monitoring completed with $warning_count warnings"
                        return 1  # Warning exit code
                    fi
                fi
            fi
            return 0  # Success
            ;;
        1)
            return 2  # General error
            ;;
        130)
            return 130  # Interrupted by user
            ;;
        *)
            return 3  # Monitoring failure
            ;;
    esac
}

# Main execution
main() {
    # In non-interactive mode, suppress headers
    if [[ "$NON_INTERACTIVE" != "true" ]]; then
        log_info "AWS Service Monitor Orchestrator Script"
        log_info "========================================"
    fi
    
    # Check dependencies
    check_dependencies
    
    # Determine output file for exit code analysis
    local output_file=""
    for arg in "${ORCHESTRATOR_ARGS[@]}"; do
        if [[ "$arg" == --output-dir ]]; then
            local idx
            for idx in "${!ORCHESTRATOR_ARGS[@]}"; do
                if [[ "${ORCHESTRATOR_ARGS[idx]}" == "$arg" ]]; then
                    output_file="${ORCHESTRATOR_ARGS[idx+1]}/latest_monitor_results.json"
                    break
                fi
            done
        fi
    done
    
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
        batch)
            # Extract services from ORCHESTRATOR_ARGS for batch processing
            local batch_services=""
            for ((i=0; i<${#ORCHESTRATOR_ARGS[@]}; i++)); do
                if [[ "${ORCHESTRATOR_ARGS[i]}" == "--service" ]]; then
                    batch_services="${ORCHESTRATOR_ARGS[i+1]}"
                    break
                fi
            done
            run_batch_monitoring "$batch_services" "$BATCH_CONFIG"
            ;;
        *)
            log_error "Unknown command: $COMMAND"
            usage
            exit 1
            ;;
    esac
    
    local exit_code=$?
    
    # Handle exit codes for CI/CD integration
    if [[ "$EXIT_CODES" == "true" ]]; then
        handle_exit_codes $exit_code "$output_file"
        exit_code=$?
    fi
    
    if [ $exit_code -eq 0 ]; then
        log_success "Script completed successfully"
    elif [ $exit_code -eq 1 ]; then
        log_warning "Script completed with warnings"
    else
        log_error "Script completed with errors (exit code: $exit_code)"
    fi
    
    return $exit_code
}

# Run main function
main "$@"
