#!/bin/bash

# Example script in subdirectory showing how to source common utilities
# This demonstrates absolute path handling from any script location

# Method 1: Find the utilities relative to this script's location
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
UTILS_DIR="$(cd "${SCRIPT_DIR}/../utils" && pwd)"
# shellcheck source=../utils/common.sh
source "${UTILS_DIR}/common.sh"

# Alternative Method 2: Source from project root
# PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# source "${PROJECT_ROOT}/scripts/utils/common.sh"

# Script usage function
usage() {
    cat << EOF
Usage: $(basename "${0}") [OPTIONS]

Example deployment script demonstrating common utilities from subdirectory.

Options:
    -f, --force     Force deployment without confirmation
    -y, --yes       Auto-confirm all prompts
    -d, --debug     Enable debug output
    -h, --help      Show this help message
EOF
}

main() {
    # Initialize the script
    init_script "Example Deploy Script" "Demonstrates utilities from subdirectory"
    
    # Parse arguments
    parse_args "$@"
    
    # Example deployment logic
    info "This is a deployment script in a subdirectory"
    info "Project root: ${PROJECT_ROOT}"
    info "Script directory: ${SCRIPT_DIR}"
    info "Utils directory: ${UTILS_DIR}"
    
    # Example: Check if deployment should proceed
    if ! confirm "Proceed with deployment?" "n"; then
        info "Deployment cancelled"
        exit 0
    fi
    
    success "Deployment completed successfully!"
}

main "$@"
