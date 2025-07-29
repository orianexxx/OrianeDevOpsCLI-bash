#!/bin/bash

# Quick Deploy script
# Chains the following operations: build, push to ECR, and deploy to EKS.

set -euo pipefail

# Load common utilities and environment
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/../utils/common.sh"

# Initialize script
init_script "Quick Deploy" "Automate build, push, and deploy operations" true

# Ensure required environment variables are set
require_env PROJECT_NAME APP_DOMAIN

# Define operations
operations=(
    "build-image"
    "push-ecr"
    "deploy-eks"
)

log "INFO" "Starting Quick Deploy..."

for operation in "${operations[@]}"; do
    case $operation in
        "build-image")
            script_path="${SCRIPT_DIR}/../build/build-image.sh"
            ;;
        "push-ecr")
            script_path="${SCRIPT_DIR}/push-ecr.sh"
            ;;
        "deploy-eks")
            script_path="${SCRIPT_DIR}/deploy-eks.sh"
            ;;
        *)
            fatal "Unknown operation: $operation" 1
            ;;
    esac
    
    if [[ ! -f "$script_path" ]]; then
        fatal "Script not found: $script_path" 1
    fi
    
    log "INFO" "Executing $operation"
    bash "$script_path"
    log "SUCCESS" "$operation completed"
    sleep 2  # Optional delay between operations
    
    # Prompt user for continuation if not forced
    if [[ "${FORCE:-false}" != "true" ]]; then
        confirm_or_exit "Continue with next operation?"
    fi

done

log "SUCCESS" "Quick Deploy completed successfully"
