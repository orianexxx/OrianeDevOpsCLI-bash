#!/bin/bash

# =============================================================================
# EKS Cluster Creation Script - Oriane Cloud SDK
# =============================================================================
# Creates an EKS cluster using existing VPC infrastructure.
# Handles cluster creation with proper version and networking configuration.
#
# Features:
# - Creates EKS cluster if it doesn't exist
# - Uses existing VPC to avoid limits
# - Configurable cluster version and region
# - Dry-run mode support
#
# Usage:
#   ./eks-create-cluster.sh [--dry-run]
#
# Environment Variables Required:
#   CLUSTER_NAME, EKS_VERSION, AWS_REGION
# =============================================================================

set -euo pipefail

# Source common utilities
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
UTILS_DIR="$(cd "${SCRIPT_DIR}/../utils" && pwd)"

source "${UTILS_DIR}/common.sh"

# Load environment variables from the chain (.env.k8s → .env.eks → .env)
load_env_chain "$(pwd)/.env.k8s" "$(pwd)/.env.eks" "$(pwd)/.env"

# Parse command line arguments
DRY_RUN=false
for arg in "$@"; do
    case $arg in
        --dry-run)
            DRY_RUN=true
            shift
            ;;
        -h|--help)
            echo "Usage: $0 [--dry-run]"
            echo "Creates EKS cluster using configuration from .env file"
            exit 0
            ;;
        *)
            ;;
    esac
done

# Function to execute or print commands based on dry-run mode
execute_or_print() {
    local cmd="$1"
    if [[ "$DRY_RUN" == "true" ]]; then
        echo "[DRY-RUN] Would execute: $cmd"
    else
        eval "$cmd"
    fi
}

# Load environment configuration
load_env_config() {
    # Environment already loaded via load_env_chain.
    if [[ "$DRY_RUN" == "true" ]]; then
        if [[ ! -f "$(pwd)/.env" && ! -f "$(pwd)/.env.eks" && ! -f "$(pwd)/.env.k8s" ]]; then
            warn "No environment file (.env.k8s|.env.eks|.env) found. Using sample values for dry-run."
            CLUSTER_NAME="oriane-pipeline-api-cluster"
            EKS_VERSION="1.33"
            AWS_REGION="us-east-1"
        fi
    fi
    return
}
    ENV_FILE="$(pwd)/.env"
    if [[ "$DRY_RUN" == "true" ]]; then
        if [[ ! -f "$ENV_FILE" ]]; then
            warn ".env file not found in current directory. Using sample values for dry run."
            # Use sample values for dry run
            CLUSTER_NAME="oriane-pipeline-api-cluster"
            EKS_VERSION="1.33"
            AWS_REGION="us-east-1"
        else
            source "$ENV_FILE"
        fi
    else
        [[ -f "$ENV_FILE" ]] || { error ".env not found in current directory"; }
        source "$ENV_FILE"
    fi
}

# Validate required environment variables
validate_environment() {
    if [[ -z "${CLUSTER_NAME:-}" || -z "${EKS_VERSION:-}" || -z "${AWS_REGION:-}" ]]; then
        error "Required environment variables missing. Please check your .env file."
        error "Required: CLUSTER_NAME, EKS_VERSION, AWS_REGION"
        exit 1
    fi
}

# Create EKS cluster
create_eks_cluster() {
    info "Creating EKS Cluster if not exists..."
    
    if [[ "$DRY_RUN" == "true" ]]; then
        echo "[DRY-RUN] Would check if cluster exists: eksctl get cluster --name '$CLUSTER_NAME' --region '$AWS_REGION'"
        echo "[DRY-RUN] Would use existing VPC: vpc-0c3ab41805ec7bf44"
        echo "[DRY-RUN] Would query subnets: aws ec2 describe-subnets --filters 'Name=vpc-id,Values=vpc-0c3ab41805ec7bf44' --query 'Subnets[?AvailabilityZone!=\`us-east-1e\`].SubnetId' --output text | tr '\t' ','"
        echo "[DRY-RUN] Would create cluster: eksctl create cluster --name '$CLUSTER_NAME' --region '$AWS_REGION' --vpc-public-subnets 'subnet-123,subnet-456' --nodes 1 --managed --version '$EKS_VERSION'"
        success "EKS Cluster '$CLUSTER_NAME' would be created"
    else
        if ! eksctl get cluster --name "$CLUSTER_NAME" --region "$AWS_REGION" 2>/dev/null; then
            # Use existing VPC to avoid hitting VPC limits
            EXISTING_VPC="vpc-0c3ab41805ec7bf44"
            
            # Get subnets for the existing VPC (excluding us-east-1e)
            SUBNETS=$(aws ec2 describe-subnets --filters "Name=vpc-id,Values=$EXISTING_VPC" --query "Subnets[?AvailabilityZone!=\`us-east-1e\`].SubnetId" --output text | tr '\t' ',')
            
            info "Using existing VPC: $EXISTING_VPC"
            info "Using subnets: $SUBNETS"
            
            eksctl create cluster \
                --name "$CLUSTER_NAME" \
                --region "$AWS_REGION" \
                --vpc-public-subnets "$SUBNETS" \
                --nodes 1 \
                --managed \
                --version "$EKS_VERSION"
            success "EKS Cluster '$CLUSTER_NAME' created"
        else
            success "EKS Cluster '$CLUSTER_NAME' already exists"
        fi
    fi
}

main() {
    init_script "EKS Cluster Creation" "Creates EKS cluster with proper networking configuration" "false"
    
    if [[ "$DRY_RUN" == "true" ]]; then
        info "Running in DRY-RUN mode - no actual AWS calls will be made"
    fi
    
    load_env_config
    validate_environment
    require_commands eksctl aws
    
    create_eks_cluster
    
    success "EKS cluster creation process completed!"
}

# Execute main function
main "$@"
