#!/bin/bash

# =============================================================================
# Example Retro-Styled AWS Operation Script
# =============================================================================
# Demonstrates applying retro styling to an AWS operation script with basic
# echo and prompt replacements.
# =============================================================================

set -euo pipefail

# Load common utilities
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
UTILS_DIR="${SCRIPT_DIR}/utils"
source "${UTILS_DIR}/common.sh"

# Script-specific usage function
usage() {
    retro_banner "EXAMPLE RETRO UPDATE" "Applying retro styling to AWS CLI"
    
    cat << EOF
Usage: $(basename "${0}") [OPTIONS]

Example script to demonstrate applying retro styling to AWS scripts.
Replaces basic echo statements with styled versions.

Options:
    --dry-run           Preview the changes without applying
    -f, --force         Force execution without confirmation
    -y, --yes           Auto-confirm all prompts
    -d, --debug         Enable debug output
    -h, --help          Show this help message

Examples:
    $(basename "${0}") --force
    $(basename "${0}") --dry-run -y

EOF
}

# Parse arguments
parse_arguments() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --dry-run)
                DRY_RUN=true
                shift
                ;;
            -f|--force)
                FORCE=true
                shift
                ;;
            -y|--yes)
                YES=true
                shift
                ;;
            -d|--debug)
                DEBUG=true
                shift
                ;;
            -h|--help)
                usage
                exit 0
                ;;
            *)
                retro_error "Unknown option: $1"
                usage
                exit 1
                ;;
        esac
    done
}

# Main script logic
demo_retro_updates() {
    retro_info "Demo: Started AWS CLI operation with retro styling"
    
    # Retro-styled confirmation
    if retro_confirm "Do you want to proceed with the demo?" "n" "banner"; then
        retro_success "Confirmed: Proceeding with AWS operation"
        # Example retro-styled progress bar
        for i in {1..5}; do
            retro_progress_bar_advanced $i 5 30 "Processing step $i"
            sleep 1
        done
        retro_success "Operation complete"
    else
        retro_warning "Operation cancelled by the user"
    fi
}

# Execute main
main() {
    parse_arguments "$@"
    
    # Initialize script
    init_script "EXAMPLE RETRO UPDATE" "Applying retro styling to AWS CLI"
    
    demo_retro_updates
}

main "$@"
