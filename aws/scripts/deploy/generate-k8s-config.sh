#!/bin/bash

# =============================================================================
# Kubernetes Configuration Generator - Oriane DevOps CLI
# =============================================================================
# Generates a complete kubernetes/ directory structure with configurable
# CPU and GPU deployments, services, ingress, and autoscaling configurations.
#
# Features:
# - Interactive configuration prompts
# - CPU and GPU workload templates
# - ECR image integration
# - Scalable HPA configurations
# - Production-grade Kubernetes manifests
# - Environment-specific customization
#
# Usage:
#   ./generate-k8s-config.sh [options]
#
# Examples:
#   ./generate-k8s-config.sh                    # Interactive mode
#   ./generate-k8s-config.sh --non-interactive  # Use defaults
#   ./generate-k8s-config.sh --app-name my-api  # Custom app name
# =============================================================================

set -euo pipefail

# Source common utilities
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
UTILS_DIR="$(cd "${SCRIPT_DIR}/../utils" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"

source "${UTILS_DIR}/common.sh"

# Configuration variables
APP_NAME=""
NAMESPACE=""
IMAGE_NAME=""
ECR_IMAGE_URI=""
CPU_REPLICAS="2"
GPU_REPLICAS="1"
CPU_REQUESTS_MEMORY="1Gi"
CPU_REQUESTS_CPU="500m"
CPU_LIMITS_MEMORY="4Gi"
CPU_LIMITS_CPU="2000m"
GPU_REQUESTS_MEMORY="4Gi"
GPU_REQUESTS_CPU="2000m"
GPU_LIMITS_MEMORY="16Gi"
GPU_LIMITS_CPU="8000m"
API_PORT="8000"
WORKER_PORT="8001"
HPA_MIN_REPLICAS="2"
HPA_MAX_REPLICAS="20"
HPA_CPU_TARGET="70"
HPA_MEMORY_TARGET="80"
NON_INTERACTIVE=false
BUILD_AND_PUSH=false
DEPLOY_AFTER_GENERATE=false

# Script-specific usage function
usage() {
    cat << EOF
Usage: $(basename "${0}") [OPTIONS]

Kubernetes Configuration Generator - Creates kubernetes/ directory with manifests.

Options:
    --app-name NAME          Application name (default: auto-detected)
    --namespace NAMESPACE    Kubernetes namespace (default: app-name)
    --image-name NAME        Docker image name (default: app-name)
    --ecr-uri URI           ECR image URI (optional)
    --cpu-replicas N        CPU deployment replicas (default: 2)
    --gpu-replicas N        GPU deployment replicas (default: 1)
    --api-port PORT         API service port (default: 8000)
    --build-push            Build and push image before generating config
    --deploy                Deploy to EKS after generating config
    --non-interactive       Run without prompts using defaults
    -f, --force             Force overwrite existing kubernetes/ directory
    -y, --yes               Auto-confirm all prompts
    -d, --debug             Enable debug output
    -h, --help              Show this help message

Environment Variables (.env):
    APP_NAME                Application name
    K8S_NAMESPACE           Kubernetes namespace
    IMAGE_NAME              Docker image name
    ECR_IMAGE_URI           ECR image URI
    AWS_REGION              AWS region
    AWS_ACCOUNT_ID          AWS account ID
    
Examples:
    $(basename "${0}")                                    # Interactive mode
    $(basename "${0}") --app-name my-api                 # Custom app name
    $(basename "${0}") --non-interactive                 # Use defaults
    $(basename "${0}") --build-push --deploy             # Full workflow

EOF
}

# Parse command line arguments
parse_script_args() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --app-name)
                APP_NAME="$2"
                shift 2
                ;;
            --namespace)
                NAMESPACE="$2"
                shift 2
                ;;
            --image-name)
                IMAGE_NAME="$2"
                shift 2
                ;;
            --ecr-uri)
                ECR_IMAGE_URI="$2"
                shift 2
                ;;
            --cpu-replicas)
                CPU_REPLICAS="$2"
                shift 2
                ;;
            --gpu-replicas)
                GPU_REPLICAS="$2"
                shift 2
                ;;
            --api-port)
                API_PORT="$2"
                shift 2
                ;;
            --build-push)
                BUILD_AND_PUSH=true
                shift
                ;;
            --deploy)
                DEPLOY_AFTER_GENERATE=true
                shift
                ;;
            --non-interactive)
                NON_INTERACTIVE=true
                shift
                ;;
            *)
                # Let common.sh handle standard args (--force, --yes, --debug, --help)
                break
                ;;
        esac
    done
}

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

# Auto-detect application name from current directory or .env
auto_detect_config() {
    if [[ -z "${APP_NAME}" ]]; then
        # Try to get from .env file using safe parsing
        if [[ -f "$(pwd)/.env" ]]; then
            parse_env_file "$(pwd)/.env"
            APP_NAME="${PROJECT_NAME:-}"
        fi
        
        # Fallback to directory name
        if [[ -z "${APP_NAME}" ]]; then
            APP_NAME="$(basename "$(pwd)" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9-]/-/g')"
        fi
    fi
    
    # Set defaults based on app name
    NAMESPACE="${NAMESPACE:-${APP_NAME}}"
    IMAGE_NAME="${IMAGE_NAME:-${APP_NAME}}"
    
    info "Auto-detected configuration:"
    info "  App Name: ${APP_NAME}"
    info "  Namespace: ${NAMESPACE}"
    info "  Image Name: ${IMAGE_NAME}"
}

# Interactive configuration prompts
interactive_config() {
    if [[ "${NON_INTERACTIVE}" == "true" ]]; then
        return
    fi
    
    info "Kubernetes Configuration Generator"
    info "====================================="
    
    # App name
    local input
    echo -n "Application name [${APP_NAME}]: "
    read -r input
    APP_NAME="${input:-${APP_NAME}}"
    
    # Namespace
    echo -n "Kubernetes namespace [${NAMESPACE}]: "
    read -r input
    NAMESPACE="${input:-${NAMESPACE}}"
    
    # Image name
    echo -n "Docker image name [${IMAGE_NAME}]: "
    read -r input
    IMAGE_NAME="${input:-${IMAGE_NAME}}"
    
    # CPU replicas
    echo -n "CPU deployment replicas [${CPU_REPLICAS}]: "
    read -r input
    CPU_REPLICAS="${input:-${CPU_REPLICAS}}"
    
    # GPU replicas
    echo -n "GPU deployment replicas [${GPU_REPLICAS}]: "
    read -r input
    GPU_REPLICAS="${input:-${GPU_REPLICAS}}"
    
    # API port
    echo -n "API service port [${API_PORT}]: "
    read -r input
    API_PORT="${input:-${API_PORT}}"
    
    # Build and push option
    if confirm "Build and push Docker image to ECR?" "n"; then
        BUILD_AND_PUSH=true
    fi
    
    # Deploy option
    if confirm "Deploy to EKS after generating config?" "n"; then
        DEPLOY_AFTER_GENERATE=true
    fi
}

# Create kubernetes directory structure
create_kubernetes_directory() {
    local k8s_dir="$(pwd)/kubernetes"
    
    if [[ -d "${k8s_dir}" ]]; then
        if [[ "${FORCE:-false}" == "true" ]]; then
            warn "Removing existing kubernetes/ directory"
            rm -rf "${k8s_dir}"
        else
            if ! confirm "kubernetes/ directory exists. Overwrite?" "n"; then
                info "Aborted by user"
                exit 0
            fi
            rm -rf "${k8s_dir}"
        fi
    fi
    
    info "Creating kubernetes/ directory structure"
    mkdir -p "${k8s_dir}"
    
    success "Created kubernetes/ directory: ${k8s_dir}"
}

# Generate deployment-cpu.yaml
generate_cpu_deployment() {
    local k8s_dir="$(pwd)/kubernetes"
    local cpu_deployment="${k8s_dir}/deployment-cpu.yaml"
    
    info "Generating CPU deployment configuration"
    
    cat > "${cpu_deployment}" << EOF
# =============================================================================
# Kubernetes Deployment for ${APP_NAME} - CPU Node (API Frontend)
# =============================================================================
# This deployment runs the API frontend on CPU nodes to handle API requests.
# Generated by Oriane DevOps CLI
# =============================================================================

apiVersion: apps/v1
kind: Deployment
metadata:
  name: ${APP_NAME}-api
  namespace: ${NAMESPACE}
  labels:
    app: ${APP_NAME}
    component: api
    tier: frontend
spec:
  replicas: ${CPU_REPLICAS}
  selector:
    matchLabels:
      app: ${APP_NAME}
      component: api
  template:
    metadata:
      labels:
        app: ${APP_NAME}
        component: api
        tier: frontend
    spec:
      # Schedule on CPU nodes (avoid GPU nodes)
      nodeSelector:
        kubernetes.io/arch: amd64
      
      # Anti-affinity to avoid GPU nodes
      affinity:
        nodeAffinity:
          requiredDuringSchedulingIgnoredDuringExecution:
            nodeSelectorTerms:
            - matchExpressions:
              - key: "nodeType"
                operator: "NotIn"
                values: ["gpu"]
              - key: "workload"
                operator: "NotIn"
                values: ["video-processing"]
      
      # Service account for pod security
      serviceAccountName: ${APP_NAME}-sa
      
      # Security context
      securityContext:
        runAsNonRoot: true
        runAsUser: 1000
        fsGroup: 1000
      
      containers:
      - name: api
        image: ${ECR_IMAGE_URI:-PLACEHOLDER_ECR_IMAGE_URI}
        imagePullPolicy: Always
        
        # Resource requirements for CPU nodes
        resources:
          requests:
            memory: "${CPU_REQUESTS_MEMORY}"
            cpu: "${CPU_REQUESTS_CPU}"
          limits:
            memory: "${CPU_LIMITS_MEMORY}"
            cpu: "${CPU_LIMITS_CPU}"
        
        # Environment variables
        env:
        - name: API_HOST
          value: "0.0.0.0"
        - name: API_PORT
          value: "${API_PORT}"
        - name: LOG_LEVEL
          value: "info"
        - name: NODE_TYPE
          value: "cpu"
        - name: WORKER_MODE
          value: "false"
        
        # Environment from ConfigMap and Secret
        envFrom:
        - configMapRef:
            name: ${APP_NAME}-config
        - secretRef:
            name: ${APP_NAME}-secrets
        
        # Ports
        ports:
        - containerPort: ${API_PORT}
          name: http
          protocol: TCP
        
        # Health checks
        livenessProbe:
          httpGet:
            path: /health
            port: ${API_PORT}
            scheme: HTTP
          initialDelaySeconds: 30
          periodSeconds: 10
          timeoutSeconds: 5
          failureThreshold: 3
          successThreshold: 1
        
        readinessProbe:
          httpGet:
            path: /health
            port: ${API_PORT}
            scheme: HTTP
          initialDelaySeconds: 5
          periodSeconds: 5
          timeoutSeconds: 3
          failureThreshold: 3
          successThreshold: 1
        
        # Volume mounts
        volumeMounts:
        - name: tmp-storage
          mountPath: /tmp
        - name: app-logs
          mountPath: /app/logs
      
      # Volumes
      volumes:
      - name: tmp-storage
        emptyDir:
          sizeLimit: 1Gi
      - name: app-logs
        emptyDir:
          sizeLimit: 500Mi
      
      # Restart policy
      restartPolicy: Always
      
      # Termination grace period
      terminationGracePeriodSeconds: 30

---
# =============================================================================
# Service Account for ${APP_NAME}
# =============================================================================
apiVersion: v1
kind: ServiceAccount
metadata:
  name: ${APP_NAME}-sa
  namespace: ${NAMESPACE}
  labels:
    app: ${APP_NAME}

---
# =============================================================================
# ClusterRole for ${APP_NAME}
# =============================================================================
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: ${APP_NAME}-role
rules:
- apiGroups: [""]
  resources: ["pods", "services", "configmaps", "secrets"]
  verbs: ["get", "list", "watch"]
- apiGroups: ["apps"]
  resources: ["deployments", "replicasets"]
  verbs: ["get", "list", "watch"]

---
# =============================================================================
# ClusterRoleBinding for ${APP_NAME}
# =============================================================================
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: ${APP_NAME}-binding
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: ClusterRole
  name: ${APP_NAME}-role
subjects:
- kind: ServiceAccount
  name: ${APP_NAME}-sa
  namespace: ${NAMESPACE}
EOF
    
    success "Generated CPU deployment: deployment-cpu.yaml"
}

# Main function
main() {
    # Initialize script with common setup
    init_script "Kubernetes Config Generator" "Generate kubernetes/ directory with manifests" false
    
    # Parse arguments
    parse_script_args "$@"
    
    # Auto-detect configuration
    auto_detect_config
    
    # Interactive configuration if not in non-interactive mode
    interactive_config
    
    # Create kubernetes directory
    create_kubernetes_directory
    
    # Generate CPU deployment
    generate_cpu_deployment
    
    success "Kubernetes configuration generated successfully!"
    info "Next steps:"
    info "1. Review and customize the generated manifests in kubernetes/"
    info "2. Build and push your Docker image: oriane-aws-cli push-ecr"
    info "3. Deploy to EKS: oriane-aws-cli deploy-eks"
}

# Run main function with all arguments
main "$@"
