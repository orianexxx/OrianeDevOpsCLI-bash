#!/bin/bash

# =============================================================================
# EKS Manifests Deployment Script - Oriane Cloud SDK
# =============================================================================
# Deploys Kubernetes manifests including ConfigMaps, Secrets, Deployments,
# Services, Ingress, and HPA configurations to EKS cluster.
#
# Features:
# - Creates namespace if not exists
# - Manages ConfigMaps and Secrets from .env file
# - Updates Docker image references in deployment files
# - Applies all Kubernetes manifests with environment substitution
# - Handles both CPU and GPU workload deployments
# - Dry-run mode support
#
# Usage:
#   ./eks-deploy-manifests.sh [--dry-run] [--image-uri ECR_IMAGE_URI]
#
# Environment Variables Required:
#   K8S_NAMESPACE, IMAGE_NAME, ECR_IMAGE_URI (or passed via --image-uri)
#   DB_PASSWORD, API_KEY, QDRANT_KEY, ALB_DOMAIN
# =============================================================================

set -euo pipefail

# Source common utilities
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
UTILS_DIR="$(cd "${SCRIPT_DIR}/../utils" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"

source "${UTILS_DIR}/common.sh"

# Load environment variables from the chain (.env.k8s → .env.eks → .env)
load_env_chain "$(pwd)/.env.k8s" "$(pwd)/.env.eks" "$(pwd)/.env"

# Parse command line arguments
DRY_RUN=false
ECR_IMAGE_URI=""

while [[ $# -gt 0 ]]; do
    case $1 in
        --dry-run)
            DRY_RUN=true
            shift
            ;;
        --image-uri)
            ECR_IMAGE_URI="$2"
            shift 2
            ;;
        -h|--help)
            echo "Usage: $0 [--dry-run] [--image-uri ECR_IMAGE_URI]"
            echo "Deploys Kubernetes manifests using configuration from .env file"
            echo ""
            echo "Options:"
            echo "  --dry-run         Show what would be done without executing"
            echo "  --image-uri URI   Override ECR image URI (required if not set in env)"
            exit 0
            ;;
        *)
            shift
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
            K8S_NAMESPACE="oriane-pipeline-api"
            IMAGE_NAME="oriane-pipeline-api"
            DB_PASSWORD="dummy-password"
            API_KEY="dummy-api-key"
            QDRANT_KEY="dummy-qdrant-key"
            ALB_DOMAIN="pipeline.api.qdrant.admin.oriane.xyz"
            if [[ -z "$ECR_IMAGE_URI" ]]; then
                ECR_IMAGE_URI="123456789012.dkr.ecr.us-east-1.amazonaws.com/oriane-pipeline-api:latest"
            fi
        fi
    fi
    return
}
    ENV_FILE="$(pwd)/.env"
    if [[ "$DRY_RUN" == "true" ]]; then
        if [[ ! -f "$ENV_FILE" ]]; then
            warn ".env file not found in current directory. Using sample values for dry run."
            # Use sample values for dry run
            K8S_NAMESPACE="oriane-pipeline-api"
            IMAGE_NAME="oriane-pipeline-api"
            DB_PASSWORD="dummy-password"
            API_KEY="dummy-api-key"
            QDRANT_KEY="dummy-qdrant-key"
            ALB_DOMAIN="pipeline.api.qdrant.admin.oriane.xyz"
            if [[ -z "$ECR_IMAGE_URI" ]]; then
                ECR_IMAGE_URI="123456789012.dkr.ecr.us-east-1.amazonaws.com/oriane-pipeline-api:0.9.0-20241201-120000"
            fi
        else
            source "$ENV_FILE"
        fi
    else
        [[ -f "$ENV_FILE" ]] || { error ".env not found in current directory"; }
        source "$ENV_FILE"
    fi
    
    # Set default values if not provided in .env
    IMAGE_NAME="${IMAGE_NAME:-oriane-pipeline-api}"
    K8S_NAMESPACE="${K8S_NAMESPACE:-oriane-pipeline-api}"
}

# Validate required environment variables
validate_environment() {
    if [[ -z "${K8S_NAMESPACE:-}" || -z "${IMAGE_NAME:-}" ]]; then
        error "Required environment variables missing. Please check your .env file."
        error "Required: K8S_NAMESPACE, IMAGE_NAME"
        exit 1
    fi
    
    if [[ -z "$ECR_IMAGE_URI" ]]; then
        error "ECR_IMAGE_URI not provided. Use --image-uri option or ensure it's set in .env"
        exit 1
    fi
    
    if [[ "$DRY_RUN" != "true" ]]; then
        if [[ -z "${DB_PASSWORD:-}" || -z "${API_KEY:-}" || -z "${QDRANT_KEY:-}" ]]; then
            error "Required secret environment variables missing. Please check your .env file."
            error "Required: DB_PASSWORD, API_KEY, QDRANT_KEY"
            exit 1
        fi
    fi
}

# Create Kubernetes namespace
create_namespace() {
    info "Creating Kubernetes namespace: $K8S_NAMESPACE"
    
    if [[ "$DRY_RUN" == "true" ]]; then
        echo "[DRY-RUN] Would create namespace: kubectl create namespace '$K8S_NAMESPACE'"
        return
    fi
    
    if kubectl get namespace "$K8S_NAMESPACE" 2>/dev/null; then
        success "Namespace '$K8S_NAMESPACE' already exists"
    else
        kubectl create namespace "$K8S_NAMESPACE"
        success "Namespace '$K8S_NAMESPACE' created"
    fi
}

# Create ConfigMaps and Secrets
create_config_and_secrets() {
    info "Creating ConfigMap and Secrets..."
    
    if [[ "$DRY_RUN" == "true" ]]; then
        echo "[DRY-RUN] Would create ConfigMap: kubectl create configmap '${IMAGE_NAME}-config' --from-env-file='$(pwd)/.env' -n '$K8S_NAMESPACE' --dry-run=client -o yaml | kubectl apply -f -"
        echo "[DRY-RUN] Would create Secret: kubectl create secret generic '${IMAGE_NAME}-secrets' --from-literal=DB_PASSWORD='***' --from-literal=API_KEY='***' --from-literal=QDRANT_KEY='***' -n '$K8S_NAMESPACE' --dry-run=client -o yaml | kubectl apply -f -"
        return
    fi
    
    # Create ConfigMap from .env file
    kubectl create configmap "${IMAGE_NAME}-config" \
        --from-env-file="$ENV_FILE" \
        -n "$K8S_NAMESPACE" \
        --dry-run=client -o yaml | kubectl apply -f -
    success "ConfigMap '${IMAGE_NAME}-config' created/updated"
    
    # Create Secrets
    kubectl create secret generic "${IMAGE_NAME}-secrets" \
        --from-literal=DB_PASSWORD="${DB_PASSWORD}" \
        --from-literal=API_KEY="${API_KEY}" \
        --from-literal=QDRANT_KEY="${QDRANT_KEY}" \
        -n "$K8S_NAMESPACE" \
        --dry-run=client -o yaml | kubectl apply -f -
    success "Secret '${IMAGE_NAME}-secrets' created/updated"
}

# Update deployment files with new image URI
update_deployment_images() {
    info "Updating deployment files with image: $ECR_IMAGE_URI"
    
    # Try different locations for Kubernetes manifests
    local potential_locations=(
        "$(pwd)/kubernetes"
        "${PROJECT_ROOT}/deploy/kubernetes"
        "${PROJECT_ROOT}/kubernetes"
    )
    
    local deployment_files=()
    
    # Find actual deployment files
    for location in "${potential_locations[@]}"; do
        if [[ -d "$location" ]]; then
            for file in "$location/deployment-cpu.yaml" "$location/deployment-gpu.yaml" "$location/deployment.yaml"; do
                if [[ -f "$file" ]]; then
                    deployment_files+=("$file")
                fi
            done
            break  # Use first location that exists
        fi
    done
    
    if [[ ${#deployment_files[@]} -eq 0 ]]; then
        warn "No deployment files found in any of these locations:"
        for location in "${potential_locations[@]}"; do
            warn "  - $location"
        done
        return 1
    fi
    
    if [[ "$DRY_RUN" == "true" ]]; then
        for file in "${deployment_files[@]}"; do
            if [[ -f "$file" ]]; then
                echo "[DRY-RUN] Would update image in: $file"
                echo "[DRY-RUN] Would execute: sed -i 's|image:.*|image: $ECR_IMAGE_URI|g' '$file'"
            else
                echo "[DRY-RUN] Deployment file not found: $file"
            fi
        done
        return
    fi
    
    for file in "${deployment_files[@]}"; do
        if [[ -f "$file" ]]; then
            sed -i "s|image:.*|image: $ECR_IMAGE_URI|g" "$file"
            success "Updated image in: $(basename "$file")"
        else
            warn "Deployment file not found: $file"
        fi
    done
}

# Apply Kubernetes manifests
apply_manifests() {
    info "Applying Kubernetes manifests..."
    
    # Try different locations for Kubernetes manifests
    local potential_locations=(
        "$(pwd)/kubernetes"
        "${PROJECT_ROOT}/deploy/kubernetes"
        "${PROJECT_ROOT}/kubernetes"
    )
    
    local kubernetes_dir=""
    
    # Find the kubernetes directory
    for location in "${potential_locations[@]}"; do
        if [[ -d "$location" ]]; then
            kubernetes_dir="$location"
            break
        fi
    done
    
    if [[ -z "$kubernetes_dir" ]]; then
        error "No kubernetes directory found in any of these locations:"
        for location in "${potential_locations[@]}"; do
            error "  - $location"
        done
        return 1
    fi
    
    info "Using Kubernetes manifests from: $kubernetes_dir"
    
    # Build list of manifest files that exist
    local manifest_files=()
    local potential_files=(
        "deployment-cpu.yaml"
        "deployment-gpu.yaml" 
        "deployment.yaml"
        "service.yaml"
        "hpa.yaml"
        "configmap.yaml"
        "secret.yaml"
        "namespace.yaml"
    )
    
    for file in "${potential_files[@]}"; do
        if [[ -f "$kubernetes_dir/$file" ]]; then
            manifest_files+=("$kubernetes_dir/$file")
        fi
    done
    
    if [[ "$DRY_RUN" == "true" ]]; then
        echo "[DRY-RUN] Would apply Kubernetes manifests:"
        for file in "${manifest_files[@]}"; do
            if [[ -f "$file" ]]; then
                echo "[DRY-RUN]   kubectl apply -f '$file' -n '$K8S_NAMESPACE'"
            else
                echo "[DRY-RUN]   File not found: $file"
            fi
        done
        echo "[DRY-RUN] Would apply ingress with environment substitution: envsubst < '${PROJECT_ROOT}/deploy/kubernetes/ingress.yaml' | kubectl apply -f -"
        return
    fi
    
    # Apply standard manifests
    for file in "${manifest_files[@]}"; do
        if [[ -f "$file" ]]; then
            kubectl apply -f "$file" -n "$K8S_NAMESPACE"
            success "Applied: $(basename "$file")"
        else
            warn "Manifest file not found: $file"
        fi
    done
    
    # Apply ingress with environment variable substitution
    local potential_ingress_files=(
        "$kubernetes_dir/ingress.yaml"
        "${PROJECT_ROOT}/deploy/kubernetes/ingress.yaml"
    )
    
    local ingress_file=""
    for file in "${potential_ingress_files[@]}"; do
        if [[ -f "$file" ]]; then
            ingress_file="$file"
            break
        fi
    done
    
    if [[ -n "$ingress_file" ]]; then
        info "Applying ingress from: $ingress_file"
        if [[ -n "${ALB_DOMAIN:-}" ]]; then
            info "Using domain: $ALB_DOMAIN"
            envsubst < "$ingress_file" | kubectl apply -f -
            success "Applied ingress with environment substitution"
        else
            warn "ALB_DOMAIN not set, applying ingress without substitution"
            kubectl apply -f "$ingress_file" -n "$K8S_NAMESPACE"
            success "Applied ingress"
        fi
    else
        warn "Ingress file not found in any location"
    fi
}

# Wait for deployments to be ready
wait_for_deployments() {
    if [[ "$DRY_RUN" == "true" ]]; then
        echo "[DRY-RUN] Would wait for deployments to be ready:"
        echo "[DRY-RUN]   kubectl rollout status deployment/oriane-pipeline-api -n '$K8S_NAMESPACE' --timeout=300s"
        echo "[DRY-RUN]   kubectl rollout status deployment/oriane-pipeline-worker -n '$K8S_NAMESPACE' --timeout=300s"
        return
    fi
    
    info "Waiting for deployments to be ready..."
    
    # Wait for API deployment
    if kubectl get deployment oriane-pipeline-api -n "$K8S_NAMESPACE" 2>/dev/null; then
        kubectl rollout status deployment/oriane-pipeline-api -n "$K8S_NAMESPACE" --timeout=300s
        success "API deployment is ready"
    else
        warn "API deployment not found"
    fi
    
    # Wait for Worker deployment
    if kubectl get deployment oriane-pipeline-worker -n "$K8S_NAMESPACE" 2>/dev/null; then
        kubectl rollout status deployment/oriane-pipeline-worker -n "$K8S_NAMESPACE" --timeout=300s
        success "Worker deployment is ready"
    else
        warn "Worker deployment not found"
    fi
}

# Show deployment status
show_deployment_status() {
    info "Checking deployment status..."
    
    if [[ "$DRY_RUN" == "true" ]]; then
        echo "[DRY-RUN] Would check deployment status: kubectl get deployments -n '$K8S_NAMESPACE'"
        echo "[DRY-RUN] Would check pods: kubectl get pods -n '$K8S_NAMESPACE'"
        echo "[DRY-RUN] Would check services: kubectl get services -n '$K8S_NAMESPACE'"
        echo "[DRY-RUN] Would check ingress: kubectl get ingress -n '$K8S_NAMESPACE'"
        return
    fi
    
    kubectl get deployments -n "$K8S_NAMESPACE"
    kubectl get pods -n "$K8S_NAMESPACE"
    kubectl get services -n "$K8S_NAMESPACE"
    kubectl get ingress -n "$K8S_NAMESPACE"
}

main() {
    init_script "EKS Manifests Deployment" "Deploys Kubernetes manifests with ConfigMaps, Secrets, and workloads" "false"
    
    if [[ "$DRY_RUN" == "true" ]]; then
        info "Running in DRY-RUN mode - no actual kubectl calls will be made"
    fi
    
    load_env_config
    validate_environment
    require_commands kubectl envsubst
    
    create_namespace
    create_config_and_secrets
    update_deployment_images
    apply_manifests
    wait_for_deployments
    show_deployment_status
    
    success "Kubernetes manifests deployment completed!"
}

# Execute main function
main "$@"
