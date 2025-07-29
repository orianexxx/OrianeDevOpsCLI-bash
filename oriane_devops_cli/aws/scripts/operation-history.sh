#!/bin/bash

# Operation History and Rollback script
# Logs operations and enables rollback capabilities

set -euo pipefail

# Load common utilities and environment
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")"  pwd)"
source "${SCRIPT_DIR}/utils/common.sh"

# Initialize script
init_script "Operation Logging and Rollback" "Log operations and enable rollbacks" true

# Log file
LOG_FILE="operation_history.log"
ROLLBACK_MODE=false

# Usage
usage() {
    cat  EOF
Usage: $(basename "$0") [OPTIONS]

Log AWS operations history and enable rollback capabilities.

OPTIONS:
    --rollback            Enable rollback mode (undo last operation)
    --help                Show this help message

EXAMPLES:
    $(basename "$0")
    $(basename "$0") --rollback

EOF
}

# Log operation
log_operation() {
    local operation="$1"
    local resource="$2"
    local action="$3"
    
    echo "$(date +'%Y-%m-%d %H:%M:%S') | $operation | $resource | $action" >> "$LOG_FILE"
}

# Rollback last operation
rollback_last_operation() {
    info "Rolling back last operation..."
    
    local last_entry
    last_entry=$(tail -n 1 "$LOG_FILE" || echo "")
    
    if [[ -z "$last_entry" ]]; then
        warn "No operations found to rollback"
        return 0
    fi
    
    local operation_width
    operation_width=$(echo "$last_entry" | awk -F '|' '{print NF}')
    
    if [[ $operation_width -lt 3 ]]; then
        error "Invalid log entry format"
        return 1
    fi
    
    # Extract fields
    local timestamp operation resource action
    timestamp=$(echo "$last_entry" | awk -F '|' '{print $1}')
    operation=$(echo "$last_entry" | awk -F '|' '{print $2}')
    resource=$(echo "$last_entry" | awk -F '|' '{print $3}')
    action=$(echo "$last_entry" | awk -F '|' '{print $4}')
    
    info "Rolling back: $operation on $resource"
    
    case $operation in
        "CREATE")
            case $resource in
                "instance")
                    info "Terminating instance: $action"
                    aws ec2 terminate-instances --instance-ids "$action" /dev/null || error "Failed to terminate instance"
                    ;;
                # Add more resource rollback logic as needed
                *)
                    error "Undefined rollback for resource: $resource"
                    ;;
            esac
            ;;
        "DELETE")
            case $resource in
                "instance")
                    info "Recreating instance: $action"
                    # Example recreation code (requires instance details)
                    # aws ec2 run-instances --instance-id "$action" --other-options
                    error "Recreation logic for instances not implemented"
                    ;;
                # Add more resource recreation logic as needed
                *)
                    error "Undefined rollback for resource: $resource"
                    ;;
            esac
            ;;
        *)
            error "Undefined rollback for operation: $operation"
            ;;
    esac
    
    # Remove last entry from log
    sed -i '$ d' "$LOG_FILE"
}

# Parse arguments
parse_arguments() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --rollback)
                ROLLBACK_MODE=true
                shift
                ;;
            --help)
                usage
                exit 0
                ;;
            *)
                error "Unknown option: $1"
                usage
                exit 1
                ;;
        esac
    done
}

# Main function
main() {
    parse_arguments "$@"
    
    if [[ "$ROLLBACK_MODE" == "true" ]]; then
        rollback_last_operation
    else
        # Example operation logging
        log_operation "CREATE" "instance" "i-1234567890abcdef0"
        success "Operation logged successfully"
    fi
}

# Run main function
main "$@"

