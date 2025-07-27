#!/bin/bash

# =============================================================================
# EKS Deployment Verification Script - Oriane Cloud SDK
# =============================================================================
# Verifies EKS deployment by checking cluster health, deployments status,
# API accessibility, and external ingress connectivity.
#
# Features:
# - Checks cluster and node status
# - Verifies deployment and pod health
# - Tests API endpoints and connectivity
# - Validates ingress and load balancer configuration
# - Provides detailed health reports
# - Dry-run mode support
#
# Usage:
#   ./eks-verify.sh [--dry-run] [--skip-external]
#
# Environment Variables Required:
#   CLUSTER_NAME, K8S_NAMESPACE, ALB_DOMAIN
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
SKIP_EXTERNAL=false

while [[ $# -gt 0 ]]; do
    case $1 in
        --dry-run)
            DRY_RUN=true
            shift
            ;;
        --skip-external)
            SKIP_EXTERNAL=true
            shift
            ;;
        -h|--help)
            echo "Usage: $0 [--dry-run] [--skip-external]"
            echo "Verifies EKS deployment health and connectivity"
            echo ""
            echo "Options:"
            echo "  --dry-run         Show what would be done without executing"
            echo "  --skip-external   Skip external API connectivity tests"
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
            CLUSTER_NAME="oriane-pipeline-api-cluster"
            K8S_NAMESPACE="oriane-pipeline-api"
            ALB_DOMAIN="pipeline.api.qdrant.admin.oriane.xyz"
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
            K8S_NAMESPACE="oriane-pipeline-api"
            ALB_DOMAIN="pipeline.api.qdrant.admin.oriane.xyz"
            AWS_REGION="us-east-1"
        else
            source "$ENV_FILE"
        fi
    else
        [[ -f "$ENV_FILE" ]] || { error ".env not found in current directory"; }
        source "$ENV_FILE"
    fi
    
    # Set default values if not provided in .env
    K8S_NAMESPACE="${K8S_NAMESPACE:-oriane-pipeline-api}"
    ALB_DOMAIN="${ALB_DOMAIN:-pipeline.api.qdrant.admin.oriane.xyz}"
}

# Validate required environment variables
validate_environment() {
    if [[ -z "${CLUSTER_NAME:-}" || -z "${K8S_NAMESPACE:-}" ]]; then
        error "Required environment variables missing. Please check your .env file."
        error "Required: CLUSTER_NAME, K8S_NAMESPACE"
        exit 1
    fi
}

# Check cluster health
check_cluster_health() {
    info "Checking EKS cluster health..."
    
    if [[ "$DRY_RUN" == "true" ]]; then
        echo "[DRY-RUN] Would check cluster status: kubectl get nodes"
        echo "[DRY-RUN] Would check cluster info: kubectl cluster-info"
        echo "[DRY-RUN] Would check system pods: kubectl get pods -n kube-system"
        success "[DRY-RUN] Cluster health check would be performed"
        return
    fi
    
    # Check nodes
    info "Cluster nodes:"
    kubectl get nodes -o wide
    
    # Check if all nodes are Ready
    local not_ready_nodes
    not_ready_nodes=$(kubectl get nodes --no-headers | grep -v "Ready" | wc -l)
    if [[ "$not_ready_nodes" -eq 0 ]]; then
        success "All nodes are in Ready state"
    else
        warn "$not_ready_nodes nodes are not in Ready state"
    fi
    
    # Check cluster info
    info "Cluster information:"
    kubectl cluster-info
    
    # Check critical system pods
    info "Checking system pods health..."
    local failing_pods
    failing_pods=$(kubectl get pods -n kube-system --no-headers | grep -v -E "(Running|Completed)" | wc -l)
    if [[ "$failing_pods" -eq 0 ]]; then
        success "All system pods are healthy"
    else
        warn "$failing_pods system pods are not in Running/Completed state"
        kubectl get pods -n kube-system | grep -v -E "(Running|Completed)"
    fi
}

# Check ALB Controller
check_alb_controller() {
    info "Checking ALB Controller status..."
    
    if [[ "$DRY_RUN" == "true" ]]; then
        echo "[DRY-RUN] Would check ALB controller deployment: kubectl get deployment aws-load-balancer-controller -n kube-system"
        echo "[DRY-RUN] Would check ALB controller pods: kubectl get pods -n kube-system -l app.kubernetes.io/name=aws-load-balancer-controller"
        success "[DRY-RUN] ALB Controller check would be performed"
        return
    fi
    
    # Check ALB controller deployment
    if kubectl get deployment aws-load-balancer-controller -n kube-system 2>/dev/null; then
        local alb_ready
        alb_ready=$(kubectl get deployment aws-load-balancer-controller -n kube-system -o jsonpath='{.status.readyReplicas}')
        local alb_desired
        alb_desired=$(kubectl get deployment aws-load-balancer-controller -n kube-system -o jsonpath='{.spec.replicas}')
        
        if [[ "$alb_ready" == "$alb_desired" ]]; then
            success "ALB Controller is running ($alb_ready/$alb_desired replicas ready)"
        else
            warn "ALB Controller not fully ready ($alb_ready/$alb_desired replicas ready)"
        fi
    else
        error "ALB Controller deployment not found"
    fi
    
    # Show ALB controller pods
    kubectl get pods -n kube-system -l app.kubernetes.io/name=aws-load-balancer-controller
}

# Check application deployments
check_app_deployments() {
    info "Checking application deployments in namespace: $K8S_NAMESPACE"
    
    if [[ "$DRY_RUN" == "true" ]]; then
        echo "[DRY-RUN] Would check deployments: kubectl get deployments -n '$K8S_NAMESPACE'"
        echo "[DRY-RUN] Would check pods: kubectl get pods -n '$K8S_NAMESPACE'"
        echo "[DRY-RUN] Would check services: kubectl get services -n '$K8S_NAMESPACE'"
        echo "[DRY-RUN] Would check ingress: kubectl get ingress -n '$K8S_NAMESPACE'"
        success "[DRY-RUN] Application deployment check would be performed"
        return
    fi
    
    # Check if namespace exists
    if ! kubectl get namespace "$K8S_NAMESPACE" 2>/dev/null; then
        error "Namespace '$K8S_NAMESPACE' not found"
        return
    fi
    
    # Check deployments
    info "Deployments:"
    kubectl get deployments -n "$K8S_NAMESPACE"
    
    # Check pods
    info "Pods:"
    kubectl get pods -n "$K8S_NAMESPACE" -o wide
    
    # Count pod states
    local running_pods
    running_pods=$(kubectl get pods -n "$K8S_NAMESPACE" --no-headers | grep -c "Running" || echo "0")
    local total_pods
    total_pods=$(kubectl get pods -n "$K8S_NAMESPACE" --no-headers | wc -l)
    
    if [[ "$total_pods" -eq 0 ]]; then
        warn "No pods found in namespace $K8S_NAMESPACE"
    elif [[ "$running_pods" -eq "$total_pods" ]]; then
        success "All $total_pods pods are running"
    else
        warn "$running_pods out of $total_pods pods are running"
    fi
    
    # Check services
    info "Services:"
    kubectl get services -n "$K8S_NAMESPACE"
    
    # Check ingress
    info "Ingress:"
    kubectl get ingress -n "$K8S_NAMESPACE"
}

# Test internal API connectivity
test_internal_api() {
    info "Testing internal API connectivity..."
    
    if [[ "$DRY_RUN" == "true" ]]; then
        echo "[DRY-RUN] Would test internal API with port-forward and curl"
        success "[DRY-RUN] Internal API test would be performed"
        return
    fi
    
    # Find API pod
    local api_pod
    api_pod=$(kubectl get pods -n "$K8S_NAMESPACE" -l app=oriane-pipeline-api -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || echo "")
    
    if [[ -z "$api_pod" ]]; then
        warn "No API pod found for internal testing"
        return
    fi
    
    info "Testing API pod: $api_pod"
    
    # Test pod readiness
    if kubectl get pod "$api_pod" -n "$K8S_NAMESPACE" -o jsonpath='{.status.conditions[?(@.type=="Ready")].status}' | grep -q "True"; then
        success "API pod is ready"
    else
        warn "API pod is not ready"
        kubectl describe pod "$api_pod" -n "$K8S_NAMESPACE" | tail -10
    fi
    
    # Test API endpoint via port-forward (background process with timeout)
    info "Testing API endpoint via port-forward..."
    kubectl port-forward "pod/$api_pod" 8080:8080 -n "$K8S_NAMESPACE" &
    local pf_pid=$!
    
    # Wait a moment for port-forward to establish
    sleep 3
    
    # Test health endpoint
    if curl -s --max-time 10 http://localhost:8080/health > /dev/null 2>&1; then
        success "API health endpoint is responding"
    else
        warn "API health endpoint is not responding"
    fi
    
    # Clean up port-forward
    kill $pf_pid 2>/dev/null || true
    wait $pf_pid 2>/dev/null || true
}

# Test external API accessibility
test_external_api() {
    if [[ "$SKIP_EXTERNAL" == "true" ]]; then
        info "Skipping external API tests (--skip-external flag set)"
        return
    fi
    
    info "Testing external API accessibility..."
    
    if [[ "$DRY_RUN" == "true" ]]; then
        echo "[DRY-RUN] Would test external API: curl -s --max-time 30 https://$ALB_DOMAIN/health"
        success "[DRY-RUN] External API test would be performed"
        return
    fi
    
    if [[ -z "$ALB_DOMAIN" ]]; then
        warn "ALB_DOMAIN not set, skipping external API test"
        return
    fi
    
    # Get ingress status
    info "Checking ingress status..."
    local ingress_address
    ingress_address=$(kubectl get ingress -n "$K8S_NAMESPACE" -o jsonpath='{.items[0].status.loadBalancer.ingress[0].hostname}' 2>/dev/null || echo "")
    
    if [[ -n "$ingress_address" ]]; then
        success "Ingress load balancer address: $ingress_address"
    else
        warn "No ingress load balancer address found"
        kubectl get ingress -n "$K8S_NAMESPACE" -o yaml | grep -A 5 -B 5 "status:" || true
    fi
    
    # Test external endpoint
    info "Testing external API endpoint: https://$ALB_DOMAIN"
    
    # First check DNS resolution
    if nslookup "$ALB_DOMAIN" > /dev/null 2>&1; then
        success "DNS resolution for $ALB_DOMAIN is working"
    else
        warn "DNS resolution for $ALB_DOMAIN failed"
    fi
    
    # Test HTTPS endpoint
    local max_attempts=3
    local attempt=1
    local success_flag=false
    
    while [[ $attempt -le $max_attempts && "$success_flag" == "false" ]]; do
        info "Attempt $attempt/$max_attempts: Testing https://$ALB_DOMAIN/health"
        
        if curl -s --max-time 30 --fail "https://$ALB_DOMAIN/health" > /dev/null 2>&1; then
            success "External API is accessible at https://$ALB_DOMAIN/health"
            success_flag=true
        else
            warn "Attempt $attempt failed - External API not accessible"
            if [[ $attempt -eq $max_attempts ]]; then
                warn "External API test failed after $max_attempts attempts"
                warn "This might be due to DNS propagation delay or load balancer provisioning"
            fi
        fi
        
        ((attempt++))
        [[ "$success_flag" == "false" && $attempt -le $max_attempts ]] && sleep 10
    done
}

# Generate verification report
generate_report() {
    info "=== EKS Deployment Verification Report ==="
    
    if [[ "$DRY_RUN" == "true" ]]; then
        echo "[DRY-RUN] Would generate comprehensive verification report"
        success "All verification checks would be completed successfully"
        return
    fi
    
    echo "Cluster: $CLUSTER_NAME"
    echo "Namespace: $K8S_NAMESPACE"
    echo "Domain: ${ALB_DOMAIN:-N/A}"
    echo "Timestamp: $(date)"
    echo ""
    
    # Quick summary
    local total_nodes
    total_nodes=$(kubectl get nodes --no-headers | wc -l)
    local ready_nodes
    ready_nodes=$(kubectl get nodes --no-headers | grep -c "Ready" || echo "0")
    
    local total_pods
    total_pods=$(kubectl get pods -n "$K8S_NAMESPACE" --no-headers | wc -l 2>/dev/null || echo "0")
    local running_pods
    running_pods=$(kubectl get pods -n "$K8S_NAMESPACE" --no-headers | grep -c "Running" 2>/dev/null || echo "0")
    
    echo "Summary:"
    echo "- Nodes: $ready_nodes/$total_nodes ready"
    echo "- Pods: $running_pods/$total_pods running"
    
    if [[ -n "${ALB_DOMAIN:-}" ]]; then
        echo "- External endpoint: https://$ALB_DOMAIN"
    fi
    
    echo ""
    
    if [[ "$ready_nodes" -eq "$total_nodes" && "$running_pods" -eq "$total_pods" && "$total_pods" -gt 0 ]]; then
        success "EKS deployment verification completed successfully!"
    else
        warn "EKS deployment verification completed with some issues"
    fi
}

main() {
    init_script "EKS Deployment Verification" "Verifies EKS cluster health and application accessibility" "false"
    
    if [[ "$DRY_RUN" == "true" ]]; then
        info "Running in DRY-RUN mode - no actual verification calls will be made"
    fi
    
    load_env_config
    validate_environment
    require_commands kubectl curl nslookup
    
    check_cluster_health
    check_alb_controller
    check_app_deployments
    test_internal_api
    test_external_api
    generate_report
    
    success "EKS deployment verification completed!"
}

# Execute main function
main "$@"
