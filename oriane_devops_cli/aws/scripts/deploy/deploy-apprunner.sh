#!/bin/bash

# =============================================================================
# App Runner Deployment Script - Oriane Cloud SDK
# =============================================================================
# Creates or updates an AWS App Runner service, updates the image, and waits for healthy status.
# Supports configuration from .env file and CLI overrides.
#
# Features:
# - Creates an App Runner service if it doesn't exist
# - Updates the service with the latest Docker image
# - Waits for the service to reach a healthy status
# - Supports .env configuration with CLI overrides
# - Comprehensive error handling and status monitoring
#
# Usage:
#   ./deploy-apprunner.sh [options]
#
# Examples:
#   ./deploy-apprunner.sh                                # Use .env defaults
#   ./deploy-apprunner.sh --service-name my-service      # Override service name
#   ./deploy-apprunner.sh --image-uri 123456789012.dkr.ecr.us-east-1.amazonaws.com/my-app:latest
# =============================================================================

set -euo pipefail

# Get script directory and source utilities
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
UTILS_DIR="$(cd "${SCRIPT_DIR}/../utils" && pwd)"

# shellcheck source=../utils/common.sh
source "${UTILS_DIR}/common.sh"

# Script-specific usage function
usage() {
    cat << EOF
Usage: $(basename "${0}") [OPTIONS]

App Runner Deployment Script - Deploy or update an App Runner service.

Options:
    --service-name NAME      App Runner service name (default: from .env)
    --image-uri URI          Full ECR image URI (default: from .env or auto-detect)
    --region REGION          AWS region (default: from .env)
    --cpu CPU_UNITS          CPU units (0.25, 0.5, 1, 2, 4) (default: 1)
    --memory MEMORY_MB       Memory in MB (512, 1024, 2048, 3072, 4096, etc) (default: 2048)
    --port PORT              Container port (default: 8080)
    --auto-scaling-config    Auto scaling configuration (default: min=1,max=10)
    --wait-timeout SECONDS   Timeout for waiting for healthy status (default: 600)
    -f, --force              Force deployment without confirmation
    -y, --yes                Auto-confirm all prompts
    -d, --debug              Enable debug output
    -h, --help               Show this help message

Environment Variables (.env):
    APP_RUNNER_SERVICE_NAME  Service name
    IMAGE_URI                Full ECR image URI
    AWS_REGION               AWS region
    APP_RUNNER_CPU           CPU units
    APP_RUNNER_MEMORY        Memory in MB
    APP_RUNNER_PORT          Container port
    
Examples:
    $(basename "${0}")                                      # Use .env configuration
    $(basename "${0}") --service-name my-service           # Override service name
    $(basename "${0}") --cpu 2 --memory 4096               # Custom resources

EOF
}

# Default configuration values
DEFAULT_CPU="1"
DEFAULT_MEMORY="2048"
DEFAULT_PORT="8080"
DEFAULT_MIN_SIZE="1"
DEFAULT_MAX_SIZE="10"
DEFAULT_WAIT_TIMEOUT="600"

# Configuration variables (will be set from .env and CLI args)
APP_RUNNER_SERVICE_NAME=""
IMAGE_URI=""
AWS_REGION=""
CPU_UNITS=""
MEMORY_MB=""
CONTAINER_PORT=""
MIN_SIZE=""
MAX_SIZE=""
WAIT_TIMEOUT=""

# Parse command line arguments
parse_script_args() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --service-name)
                APP_RUNNER_SERVICE_NAME="$2"
                shift 2
                ;;
            --image-uri)
                IMAGE_URI="$2"
                shift 2
                ;;
            --region)
                AWS_REGION="$2"
                shift 2
                ;;
            --cpu)
                CPU_UNITS="$2"
                shift 2
                ;;
            --memory)
                MEMORY_MB="$2"
                shift 2
                ;;
            --port)
                CONTAINER_PORT="$2"
                shift 2
                ;;
            --wait-timeout)
                WAIT_TIMEOUT="$2"
                shift 2
                ;;
            *)
                # Let common.sh handle standard args (--force, --yes, --debug, --help)
                break
                ;;
        esac
    done
}

# Auto-detect image URI from ECR if not provided
detect_image_uri() {
    if [[ -n "${IMAGE_URI}" ]]; then
        info "Using provided image URI: ${IMAGE_URI}"
        return
    fi

    # Try to detect from ECR using environment variables
    local aws_account_id repository_name
    
    if aws_account_id=$(aws sts get-caller-identity --query Account --output text 2>/dev/null); then
        repository_name="${ECR_REPOSITORY_NAME:-oriane-search-api-v1}"
        
        # Get the most recent image from ECR
        local latest_tag
        if latest_tag=$(aws ecr describe-images --repository-name "${repository_name}" --region "${AWS_REGION}" --query 'sort_by(imageDetails,&imagePushedAt)[-1].imageTags[0]' --output text 2>/dev/null); then
            IMAGE_URI="${aws_account_id}.dkr.ecr.${AWS_REGION}.amazonaws.com/${repository_name}:${latest_tag}"
            info "Auto-detected image URI: ${IMAGE_URI}"
        else
            warn "Could not auto-detect image URI. Please specify with --image-uri"
        fi
    fi
}

# Get existing service ARN if service exists
get_service_arn() {
    aws apprunner list-services --region "${AWS_REGION}" --query "ServiceSummaryList[?ServiceName=='${APP_RUNNER_SERVICE_NAME}'].ServiceArn" --output text 2>/dev/null || echo ""
}

# Check if service exists
service_exists() {
    local service_arn
    service_arn=$(get_service_arn)
    [[ -n "${service_arn}" ]]
}

# Create App Runner service configuration
create_service_config() {
    cat << EOF
{
    "ServiceName": "${APP_RUNNER_SERVICE_NAME}",
    "SourceConfiguration": {
        "ImageRepository": {
            "ImageIdentifier": "${IMAGE_URI}",
            "ImageConfiguration": {
                "Port": "${CONTAINER_PORT}"
            },
            "ImageRepositoryType": "ECR"
        },
        "AutoDeploymentsEnabled": false
    },
    "InstanceConfiguration": {
        "Cpu": "${CPU_UNITS}",
        "Memory": "${MEMORY_MB}"
    },
    "AutoScalingConfigurationArn": ""
}
EOF
}

# Create new App Runner service
create_app_runner_service() {
    info "Creating new App Runner service: ${APP_RUNNER_SERVICE_NAME}"
    info "Configuration:"
    info "  Image URI: ${IMAGE_URI}"
    info "  CPU: ${CPU_UNITS} vCPU"
    info "  Memory: ${MEMORY_MB} MB"
    info "  Port: ${CONTAINER_PORT}"
    
    local config_file="/tmp/apprunner-config-${APP_RUNNER_SERVICE_NAME}.json"
    create_service_config > "${config_file}"
    
    if aws apprunner create-service --cli-input-json "file://${config_file}" --region "${AWS_REGION}" >/dev/null; then
        success "App Runner service creation initiated"
        rm -f "${config_file}"
    else
        rm -f "${config_file}"
        fatal "Failed to create App Runner service" 10
    fi
}

# Update existing App Runner service
update_app_runner_service() {
    local service_arn
    service_arn=$(get_service_arn)
    
    info "Updating existing App Runner service: ${APP_RUNNER_SERVICE_NAME}"
    info "Service ARN: ${service_arn}"
    info "New Image URI: ${IMAGE_URI}"
    
    local update_config
    update_config=$(cat << EOF
{
    "ServiceArn": "${service_arn}",
    "SourceConfiguration": {
        "ImageRepository": {
            "ImageIdentifier": "${IMAGE_URI}",
            "ImageConfiguration": {
                "Port": "${CONTAINER_PORT}"
            },
            "ImageRepositoryType": "ECR"
        }
    },
    "InstanceConfiguration": {
        "Cpu": "${CPU_UNITS}",
        "Memory": "${MEMORY_MB}"
    }
}
EOF
    )
    
    local config_file="/tmp/apprunner-update-${APP_RUNNER_SERVICE_NAME}.json"
    echo "${update_config}" > "${config_file}"
    
    if aws apprunner update-service --cli-input-json "file://${config_file}" --region "${AWS_REGION}" >/dev/null; then
        success "App Runner service update initiated"
        rm -f "${config_file}"
    else
        rm -f "${config_file}"
        fatal "Failed to update App Runner service" 11
    fi
}

# Deploy service (create or update)
deploy_service() {
    if service_exists; then
        update_app_runner_service
    else
        create_app_runner_service
    fi
}

# Wait for service to reach running status
wait_for_running() {
    local service_arn status elapsed_time max_time
    service_arn=$(get_service_arn)
    max_time="${WAIT_TIMEOUT}"
    elapsed_time=0
    
    info "Waiting for App Runner service to reach running status (timeout: ${max_time}s)..."
    
    while [[ ${elapsed_time} -lt ${max_time} ]]; do
        status=$(aws apprunner describe-service --service-arn "${service_arn}" --region "${AWS_REGION}" --query 'Service.Status' --output text 2>/dev/null || echo "UNKNOWN")
        
        case "${status}" in
            "RUNNING")
                success "Service is running and healthy!"
                return 0
                ;;
            "CREATE_FAILED"|"UPDATE_FAILED"|"DELETE_FAILED")
                error "Service deployment failed with status: ${status}"
                return 1
                ;;
            "OPERATION_IN_PROGRESS"|"PENDING")
                info "Service status: ${status} (${elapsed_time}s elapsed)"
                ;;
            *)
                warn "Unknown service status: ${status}"
                ;;
        esac
        
        sleep 15
        elapsed_time=$((elapsed_time + 15))
    done
    
    error "Timeout waiting for service to become healthy after ${max_time} seconds"
    return 1
}

# Get service information and display summary
display_service_info() {
    local service_arn service_url status
    service_arn=$(get_service_arn)
    
    if [[ -z "${service_arn}" ]]; then
        warn "Could not retrieve service information"
        return
    fi
    
    info "Retrieving service information..."
    
    # Get service details
    local service_info
    service_info=$(aws apprunner describe-service --service-arn "${service_arn}" --region "${AWS_REGION}" --output json 2>/dev/null)
    
    if [[ -n "${service_info}" ]]; then
        service_url=$(echo "${service_info}" | jq -r '.Service.ServiceUrl // ""')
        status=$(echo "${service_info}" | jq -r '.Service.Status // ""')
        
        echo
        success "🚀 App Runner Deployment Complete!"
        echo "=========================================================================================="
        info "Service Name: ${APP_RUNNER_SERVICE_NAME}"
        info "Service ARN: ${service_arn}"
        info "Service URL: ${service_url}"
        info "Status: ${status}"
        info "Region: ${AWS_REGION}"
        info "Image: ${IMAGE_URI}"
        echo
        info "Next steps:"
        echo "  • Test the service: curl ${service_url}"
        echo "  • Monitor logs: aws logs tail /aws/apprunner/${APP_RUNNER_SERVICE_NAME} --follow"
        echo "  • Update the service: Re-run this script with a new image URI"
        echo "=========================================================================================="
    fi
}

# Main execution function
main() {
    # Initialize script with common setup
    init_script "App Runner Deployment" "Deploy or update an App Runner service and wait for healthy status"
    
    # Parse script-specific arguments first
    parse_script_args "$@"
    
    # Then parse common arguments
    parse_args "$@"
    
    # Set configuration from environment with defaults
    AWS_REGION="${AWS_REGION:-${AWS_REGION:-us-east-1}}"
    CPU_UNITS="${CPU_UNITS:-${APP_RUNNER_CPU:-$DEFAULT_CPU}}"
    MEMORY_MB="${MEMORY_MB:-${APP_RUNNER_MEMORY:-$DEFAULT_MEMORY}}"
    CONTAINER_PORT="${CONTAINER_PORT:-${APP_RUNNER_PORT:-$DEFAULT_PORT}}"
    MIN_SIZE="${MIN_SIZE:-$DEFAULT_MIN_SIZE}"
    MAX_SIZE="${MAX_SIZE:-$DEFAULT_MAX_SIZE}"
    WAIT_TIMEOUT="${WAIT_TIMEOUT:-$DEFAULT_WAIT_TIMEOUT}"
    
    # Validate required tools
    require_commands aws jq
    require_aws
    
    # Validate required configuration
    if [[ -z "${APP_RUNNER_SERVICE_NAME}" ]]; then
        fatal "APP_RUNNER_SERVICE_NAME is required. Set it in .env or use --service-name" 3
    fi
    
    # Auto-detect image URI if not provided
    detect_image_uri
    
    if [[ -z "${IMAGE_URI}" ]]; then
        fatal "IMAGE_URI is required. Set it in .env or use --image-uri" 3
    fi
    
    info "Starting App Runner deployment..."
    info "Configuration:"
    info "  Service Name: ${APP_RUNNER_SERVICE_NAME}"
    info "  Image URI: ${IMAGE_URI}"
    info "  AWS Region: ${AWS_REGION}"
    info "  CPU: ${CPU_UNITS} vCPU"
    info "  Memory: ${MEMORY_MB} MB"
    info "  Port: ${CONTAINER_PORT}"
    
    # Execute deployment steps
    deploy_service
    
    if wait_for_running; then
        display_service_info
        success "App Runner deployment completed successfully!"
    else
        fatal "App Runner deployment failed" 12
    fi
}

# Custom cleanup for App Runner deployment
custom_cleanup() {
    # Clean up any temporary files
    rm -f /tmp/apprunner-*-${APP_RUNNER_SERVICE_NAME:-unknown}.json
    debug "App Runner deployment cleanup completed"
}

# Execute main function
main "$@"

