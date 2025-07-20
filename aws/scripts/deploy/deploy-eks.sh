#!/bin/bash

# =============================================================================
# EKS Deployment Orchestration Script - Oriane Cloud SDK
# =============================================================================
# Orchestrates modular EKS infrastructure provisioning by coordinating
# single-responsibility scripts for cluster creation, node groups, ALB setup,
# manifest deployment, and verification.
#
# Features:
# - Creates EKS cluster with proper networking
# - Sets up CPU and GPU node groups
# - Configures AWS ALB Controller
# - Deploys Kubernetes manifests
# - Verifies deployment health
# - Supports dry-run mode and image building
# - Configuration from .env file
#
# Usage:
#   ./deploy-eks.sh [options]
#
# Examples:
#   ./deploy-eks.sh                      # Full deployment with new image build
#   ./deploy-eks.sh --dry-run            # Show what would be done
#   ./deploy-eks.sh --no-rebuild         # Use existing image from ECR
#   ./deploy-eks.sh --skip-verification  # Skip final verification
# =============================================================================

set -euo pipefail

# Source common utilities
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
UTILS_DIR="$(cd "${SCRIPT_DIR}/../utils" && pwd)"
INFRA_DIR="$(cd "${SCRIPT_DIR}/../infrastructure" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"

source "${UTILS_DIR}/common.sh"

# Parse command line arguments
DRY_RUN=false
NO_REBUILD=false
SKIP_VERIFICATION=false
ECR_IMAGE_URI=""
NON_INTERACTIVE=false

show_help() {
    cat << EOF
Usage: $0 [OPTIONS]

Orchestrates EKS deployment using modular infrastructure components.

Options:
    --dry-run             Show what would be done without executing
    --no-rebuild          Skip Docker image rebuild and use existing ECR image
    --skip-verification   Skip final deployment verification
    --image-uri URI       Use specific ECR image URI (overrides build/existing)
    --non-interactive     Skip interactive prompts
    -h, --help           Show this help message

Examples:
    $0                          # Full deployment with new image build
    $0 --dry-run                # Show what would be done without executing
    $0 --no-rebuild             # Deploy using latest existing image from ECR
    $0 --skip-verification      # Skip final verification step
    $0 --image-uri ECR_URI      # Use specific ECR image

Environment:
    Configuration is loaded from .env file in the current directory.
    Required variables: CLUSTER_NAME, EKS_VERSION, AWS_REGION, K8S_NAMESPACE

EOF
}

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --dry-run)
            DRY_RUN=true
            shift
            ;;
        --no-rebuild)
            NO_REBUILD=true
            shift
            ;;
        --skip-verification)
            SKIP_VERIFICATION=true
            shift
            ;;
        --image-uri)
            ECR_IMAGE_URI="$2"
            shift 2
            ;;
        --non-interactive)
            NON_INTERACTIVE=true
            shift
            ;;
        -h|--help)
            show_help
            exit 0
            ;;
        *)
            warn "Unknown option: $1"
            shift
            ;;
    esac
done

# Safe function to parse .env files
parse_env_file() {
    local env_file="$1"
    if [[ -f "$env_file" ]]; then
        # Parse .env file safely, ignoring comments and handling quoted values
        while IFS='=' read -r key value; do
            # Skip comments and empty lines
            if [[ $key =~ ^[[:space:]]*# ]] || [[ -z "$key" ]]; then
                continue
            fi
            
            # Remove leading/trailing whitespace from key
            key=$(echo "$key" | xargs)
            
            # Remove quotes from value if present
            value=$(echo "$value" | sed 's/^"\|"$//g' | sed "s/^'\|'$//g")
            
            # Export the variable
            export "$key"="$value"
        done < "$env_file"
    fi
}

# Load environment configuration
load_env_config() {
    ENV_FILE="$(pwd)/.env"
    
    if [[ "$DRY_RUN" == "true" ]]; then
        if [[ ! -f "$ENV_FILE" ]]; then
            warn ".env file not found in current directory. Using sample values for dry run."
            return
        fi
    else
        [[ -f "$ENV_FILE" ]] || { error ".env not found in current directory"; }
    fi
    
    parse_env_file "$ENV_FILE"
}

# Build and push Docker image
build_and_push_image() {
    if [[ -n "$ECR_IMAGE_URI" ]]; then
        info "Using provided ECR image URI: $ECR_IMAGE_URI"
        return
    fi
    
    local build_script="${SCRIPT_DIR}/push-ecr.sh"
    local build_args=""
    
    if [[ "$DRY_RUN" == "true" ]]; then
        build_args="--dry-run"
    fi
    
    if [[ "$NO_REBUILD" == "true" ]]; then
        build_args="$build_args --no-rebuild"
    fi
    
    if [[ "$NON_INTERACTIVE" == "true" ]]; then
        build_args="$build_args --non-interactive"
    fi
    
    if [[ -f "$build_script" ]]; then
        info "Building and pushing Docker image..."
        bash "$build_script" $build_args
        
        # Extract ECR image URI from build script output or environment
        if [[ "$DRY_RUN" != "true" && -z "$ECR_IMAGE_URI" ]]; then
            # Try to get the most recent image from ECR if not provided
            local aws_account_id
            aws_account_id=$(aws sts get-caller-identity --query Account --output text)
            local image_name="${IMAGE_NAME:-oriane-pipeline-api}"
            local aws_region="${AWS_REGION:-us-east-1}"
            
            ECR_IMAGE_URI="${aws_account_id}.dkr.ecr.${aws_region}.amazonaws.com/${image_name}:latest"
            info "Using ECR image URI: $ECR_IMAGE_URI"
        fi
    else
        warn "Build script not found: $build_script"
        if [[ -z "$ECR_IMAGE_URI" ]]; then
            error "No image URI provided and build script not available"
        fi
    fi
}

# Deploy EKS infrastructure
deploy_infrastructure() {
    info "Starting EKS infrastructure deployment..."
    
    local dry_run_flag=""
    if [[ "$DRY_RUN" == "true" ]]; then
        dry_run_flag="--dry-run"
    fi
    
    # Step 1: Create EKS cluster
    info "Step 1: Creating EKS cluster..."
    bash "${INFRA_DIR}/eks-create-cluster.sh" $dry_run_flag
    
    # Step 2: Create node groups
    info "Step 2: Creating node groups..."
    bash "${INFRA_DIR}/eks-create-nodegroups.sh" $dry_run_flag
    
    # Step 3: Setup ALB Controller
    info "Step 3: Setting up ALB Controller..."
    bash "${INFRA_DIR}/eks-setup-alb-controller.sh" $dry_run_flag
    
    success "EKS infrastructure deployment completed!"
}

# Deploy application manifests
deploy_manifests() {
    info "Deploying application manifests..."
    
    local deploy_args=""
    if [[ "$DRY_RUN" == "true" ]]; then
        deploy_args="--dry-run"
    fi
    
    if [[ -n "$ECR_IMAGE_URI" ]]; then
        deploy_args="$deploy_args --image-uri $ECR_IMAGE_URI"
    fi
    
    bash "${INFRA_DIR}/eks-deploy-manifests.sh" $deploy_args
    
    success "Application manifests deployed!"
}

# Verify deployment
verify_deployment() {
    if [[ "$SKIP_VERIFICATION" == "true" ]]; then
        info "Skipping deployment verification (--skip-verification flag set)"
        return
    fi
    
    info "Verifying deployment..."
    
    local verify_args=""
    if [[ "$DRY_RUN" == "true" ]]; then
        verify_args="--dry-run"
    fi
    
    bash "${INFRA_DIR}/eks-verify.sh" $verify_args
    
    success "Deployment verification completed!"
}

# Main deployment orchestration
main() {
    init_script "EKS Deployment Orchestration" "Coordinates modular EKS infrastructure provisioning"
    
    if [[ "$DRY_RUN" == "true" ]]; then
        info "Running in DRY-RUN mode - no actual changes will be made"
    fi
    
    load_env_config
    require_commands kubectl aws eksctl helm
    
    # Check if infrastructure scripts exist
    local required_scripts=(
        "${INFRA_DIR}/eks-create-cluster.sh"
        "${INFRA_DIR}/eks-create-nodegroups.sh"
        "${INFRA_DIR}/eks-setup-alb-controller.sh"
        "${INFRA_DIR}/eks-deploy-manifests.sh"
        "${INFRA_DIR}/eks-verify.sh"
    )
    
    for script in "${required_scripts[@]}"; do
        if [[ ! -f "$script" ]]; then
            error "Required script not found: $script"
        fi
    done
    
    info "Starting EKS deployment orchestration..."
    info "Cluster: ${CLUSTER_NAME:-N/A}"
    info "Region: ${AWS_REGION:-N/A}"
    info "Namespace: ${K8S_NAMESPACE:-N/A}"
    
    # Execute deployment steps
    build_and_push_image
    deploy_infrastructure
    deploy_manifests
    verify_deployment
    
    if [[ "$DRY_RUN" == "true" ]]; then
        success "Dry-run of EKS deployment orchestration completed!"
    else
        success "EKS deployment orchestration completed successfully!"
        info "Your application should be available at: https://${ALB_DOMAIN:-your-domain}"
    fi
}

# Execute main function
main "$@"

