#!/bin/bash

# =============================================================================
# EKS ALB Controller Setup Script - Oriane Cloud SDK
# =============================================================================
# Sets up AWS Load Balancer Controller (ALB Controller) for EKS cluster.
# Creates IAM policies, service accounts, and installs the controller.
#
# Features:
# - Creates ALB Controller IAM policy if not exists
# - Sets up IAM service account with proper permissions
# - Installs AWS Load Balancer Controller via Helm
# - Configures cluster for ingress load balancing
# - Dry-run mode support
#
# Usage:
#   ./eks-setup-alb-controller.sh [--dry-run]
#
# Environment Variables Required:
#   CLUSTER_NAME, AWS_REGION, ALB_DOMAIN, ALB_CERTIFICATE_ARN, AWS_PROFILE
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
for arg in "$@"; do
    case $arg in
        --dry-run)
            DRY_RUN=true
            shift
            ;;
        -h|--help)
            echo "Usage: $0 [--dry-run]"
            echo "Sets up ALB Controller using configuration from .env file"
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
            AWS_REGION="us-east-1"
            ALB_DOMAIN="pipeline.api.qdrant.admin.oriane.xyz"
            ALB_CERTIFICATE_ARN="arn:aws:acm:us-east-1:123456789012:certificate/sample-cert"
            AWS_PROFILE="default"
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
            AWS_REGION="us-east-1"
            ALB_DOMAIN="pipeline.api.qdrant.admin.oriane.xyz"
            ALB_CERTIFICATE_ARN="arn:aws:acm:us-east-1:123456789012:certificate/sample-cert"
            AWS_PROFILE="default"
        else
            source "$ENV_FILE"
        fi
    else
        [[ -f "$ENV_FILE" ]] || { error ".env not found in current directory"; }
        source "$ENV_FILE"
    fi
    
    # Set default values if not provided in .env
    AWS_PROFILE="${AWS_PROFILE:-default}"
    ALB_DOMAIN="${ALB_DOMAIN:-pipeline.api.qdrant.admin.oriane.xyz}"
    ALB_CERTIFICATE_ARN="${ALB_CERTIFICATE_ARN:-}"
    ALB_POLICY_ARN_FILE="${PROJECT_ROOT}/scripts/deploy/alb-policy-arn.txt"
}

# Validate required environment variables
validate_environment() {
    if [[ -z "${CLUSTER_NAME:-}" || -z "${AWS_REGION:-}" ]]; then
        error "Required environment variables missing. Please check your .env file."
        error "Required: CLUSTER_NAME, AWS_REGION"
        exit 1
    fi
}

# Create ALB Controller IAM Policy
create_alb_iam_policy() {
    info "Setting up ALB Controller IAM Policy..."
    
    if [[ "$DRY_RUN" == "true" ]]; then
        echo "[DRY-RUN] Would create IAM policy using: bash ${PROJECT_ROOT}/scripts/deploy/01-create-iam-policy.sh"
        POLICY_ARN="arn:aws:iam::123456789012:policy/AWSLoadBalancerControllerIAMPolicy"
        info "[DRY-RUN] Would use ALB Policy ARN: ${POLICY_ARN}"
        return
    fi
    
    # Check if policy creation script exists
    if [[ -f "${PROJECT_ROOT}/scripts/deploy/01-create-iam-policy.sh" ]]; then
        bash "${PROJECT_ROOT}/scripts/deploy/01-create-iam-policy.sh"
        
        if [[ -f "${ALB_POLICY_ARN_FILE}" ]]; then
            POLICY_ARN=$(cat "${ALB_POLICY_ARN_FILE}")
            info "ALB Policy ARN: ${POLICY_ARN}"
        else
            error "ALB IAM Policy ARN file not found."
        fi
    else
        # Create the policy inline if the script doesn't exist
        info "Creating ALB Controller IAM policy inline..."
        
        # Download the policy document
        curl -o /tmp/iam-policy.json https://raw.githubusercontent.com/kubernetes-sigs/aws-load-balancer-controller/v2.7.2/docs/install/iam_policy.json
        
        # Create the policy
        AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
        POLICY_ARN="arn:aws:iam::${AWS_ACCOUNT_ID}:policy/AWSLoadBalancerControllerIAMPolicy"
        
        if aws iam get-policy --policy-arn "$POLICY_ARN" 2>/dev/null; then
            info "ALB Controller IAM policy already exists"
        else
            aws iam create-policy \
                --policy-name AWSLoadBalancerControllerIAMPolicy \
                --policy-document file:///tmp/iam-policy.json
            success "ALB Controller IAM policy created"
        fi
        
        # Save the policy ARN for reference
        mkdir -p "$(dirname "${ALB_POLICY_ARN_FILE}")"
        echo "$POLICY_ARN" > "${ALB_POLICY_ARN_FILE}"
        
        rm -f /tmp/iam-policy.json
    fi
}

# Setup IAM Service Account for ALB Controller
setup_alb_service_account() {
    info "Setting up ALB Controller service account..."
    
    if [[ "$DRY_RUN" == "true" ]]; then
        echo "[DRY-RUN] Would create service account: eksctl create iamserviceaccount --cluster='$CLUSTER_NAME' --namespace=kube-system --name=aws-load-balancer-controller --role-name 'AmazonEKSLoadBalancerControllerRole' --attach-policy-arn='$POLICY_ARN' --region='$AWS_REGION' --approve"
        success "[DRY-RUN] ALB Controller service account would be created"
        return
    fi
    
    # Check if service account already exists
    if kubectl get serviceaccount aws-load-balancer-controller -n kube-system 2>/dev/null; then
        info "ALB Controller service account already exists"
    else
        eksctl create iamserviceaccount \
            --cluster="$CLUSTER_NAME" \
            --namespace=kube-system \
            --name=aws-load-balancer-controller \
            --role-name "AmazonEKSLoadBalancerControllerRole" \
            --attach-policy-arn="$POLICY_ARN" \
            --region="$AWS_REGION" \
            --approve
        success "ALB Controller service account created"
    fi
}

# Install ALB Controller via Helm
install_alb_controller() {
    info "Installing AWS Load Balancer Controller..."
    
    if [[ "$DRY_RUN" == "true" ]]; then
        echo "[DRY-RUN] Would add EKS Helm repository: helm repo add eks https://aws.github.io/eks-charts"
        echo "[DRY-RUN] Would update Helm repositories: helm repo update"
        echo "[DRY-RUN] Would install ALB controller: helm install aws-load-balancer-controller eks/aws-load-balancer-controller -n kube-system --set clusterName='$CLUSTER_NAME' --set serviceAccount.create=false --set serviceAccount.name=aws-load-balancer-controller --set region='$AWS_REGION' --set vpcId=vpc-0c3ab41805ec7bf44"
        success "[DRY-RUN] ALB Controller would be installed"
        return
    fi
    
    # Check if ALB controller is already installed
    if helm list -n kube-system | grep -q aws-load-balancer-controller; then
        info "AWS Load Balancer Controller already installed"
    else
        # Add EKS Helm repository
        helm repo add eks https://aws.github.io/eks-charts
        helm repo update
        
        # Get VPC ID from cluster
        VPC_ID=$(aws eks describe-cluster --name "$CLUSTER_NAME" --region "$AWS_REGION" --query "cluster.resourcesVpcConfig.vpcId" --output text)
        
        # Install the controller
        helm install aws-load-balancer-controller eks/aws-load-balancer-controller \
            -n kube-system \
            --set clusterName="$CLUSTER_NAME" \
            --set serviceAccount.create=false \
            --set serviceAccount.name=aws-load-balancer-controller \
            --set region="$AWS_REGION" \
            --set vpcId="$VPC_ID"
        
        success "AWS Load Balancer Controller installed"
    fi
    
    # Wait for deployment to be ready
    if [[ "$DRY_RUN" != "true" ]]; then
        info "Waiting for ALB Controller deployment to be ready..."
        kubectl wait --for=condition=available --timeout=300s deployment/aws-load-balancer-controller -n kube-system
        success "ALB Controller deployment is ready"
    fi
}

# Verify ALB Controller installation
verify_alb_controller() {
    info "Verifying ALB Controller installation..."
    
    if [[ "$DRY_RUN" == "true" ]]; then
        echo "[DRY-RUN] Would check ALB controller pods: kubectl get pods -n kube-system -l app.kubernetes.io/name=aws-load-balancer-controller"
        echo "[DRY-RUN] Would check ALB controller deployment: kubectl get deployment aws-load-balancer-controller -n kube-system"
        success "[DRY-RUN] ALB Controller verification would be complete"
        return
    fi
    
    # Check if pods are running
    if kubectl get pods -n kube-system -l app.kubernetes.io/name=aws-load-balancer-controller | grep -q "Running"; then
        success "ALB Controller pods are running"
    else
        warn "ALB Controller pods are not yet running, checking status..."
        kubectl get pods -n kube-system -l app.kubernetes.io/name=aws-load-balancer-controller
    fi
    
    # Show deployment status
    kubectl get deployment aws-load-balancer-controller -n kube-system
}

main() {
    init_script "EKS ALB Controller Setup" "Sets up AWS Load Balancer Controller for ingress traffic" "false"
    
    if [[ "$DRY_RUN" == "true" ]]; then
        info "Running in DRY-RUN mode - no actual AWS calls will be made"
    fi
    
    load_env_config
    validate_environment
    require_commands eksctl aws kubectl helm
    
    create_alb_iam_policy
    setup_alb_service_account
    install_alb_controller
    verify_alb_controller
    
    success "ALB Controller setup completed!"
}

# Execute main function
main "$@"
