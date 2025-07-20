#!/bin/bash

# Example operational script demonstrating common utilities usage
# This script shows how to properly source and use the utility functions

# Source the common utilities (using absolute path approach)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=utils/common.sh
source "${SCRIPT_DIR}/utils/common.sh"

# Script-specific usage function
usage() {
    cat << EOF
Usage: $(basename "${0}") [OPTIONS]

Example operational script demonstrating common utilities.

Options:
    -f, --force     Force execution without confirmation
    -y, --yes       Auto-confirm all prompts
    -d, --debug     Enable debug output
    -h, --help      Show this help message

Examples:
    $(basename "${0}")                    # Run with prompts
    $(basename "${0}") --force --debug    # Run in force mode with debug
EOF
}

# Script-specific cleanup function (optional)
custom_cleanup() {
    info "Performing custom cleanup operations"
    # Add any script-specific cleanup here
}

# Main script logic
main() {
    # Initialize script with header and environment loading
    init_script "Example Operation Script" "Demonstrates common utilities usage"
    
    # Parse command line arguments
    parse_args "$@"
    
    # Example: Check required commands
    require_commands "curl" "jq" "git"
    
    # Example: Load and validate environment variables
    # require_env "AWS_REGION" "PROJECT_NAME"
    
    # Example: Check AWS authentication (optional)
    # require_aws
    
    # Example: Validate files and directories
    validate_directory "${PROJECT_ROOT}" "Project root"
    
    # Example: Create a directory if needed
    ensure_directory "${PROJECT_ROOT}/tmp"
    
    # Example: User confirmation
    if ! confirm "Proceed with example operations?" "y"; then
        info "Operation cancelled"
        exit 0
    fi
    
    # Example: Execute operations with error handling
    info "Starting example operations..."
    
    # Example: Backup a file (if it exists)
    if [[ -f "${PROJECT_ROOT}/.env" ]]; then
        backup_file "${PROJECT_ROOT}/.env"
    fi
    
    # Example: Retry logic for a potentially failing command
    success "Running example command with retry logic"
    retry 3 2 echo "This command will succeed"
    
    # Example: Long running operation with progress
    (
        sleep 3
        echo "Background task completed"
    ) &
    local bg_pid=$!
    
    show_progress ${bg_pid} "Processing example task"
    wait ${bg_pid}
    
    success "All example operations completed successfully!"
}

# Run main function with all arguments
main "$@"
