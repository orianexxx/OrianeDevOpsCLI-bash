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
# Absolute install location set by the global installer
LIB_DIR="/usr/local/lib/oriane-devops-cli"

source "${UTILS_DIR}/common.sh"

# Configuration variables
APP_NAME=""
NAMESPACE=""
IMAGE_NAME=""
ECR_IMAGE_URI=""

# EKS Cluster configuration (from .env.k8s)
CLUSTER_NAME=""
EKS_VERSION="1.33"
CLUSTER_ROLE_NAME="AmazonEKSAutoNodeRole"
NODE_ROLE_NAME="AmazonEKSAutoNodeRole"
CLUSTER_POLICY_NAME="Standard"
NODE_POLICY_NAME=""
AMI_FAMILY="AmazonLinux2023"
ALB_DOMAIN=""
ALB_CERTIFICATE_ARN=""

# CPU Node configuration
CPU_INSTANCE_TYPES="c6g.large,c6g.xlarge,c6g.2xlarge"
CPU_NODE_GROUP_NAME="oriane-pipeline-api-cpu-node"
CPU_MIN_NODES="2"
CPU_MAX_NODES="10"
CPU_DESIRED_NODES="3"
CPU_DISK_SIZE="80"
CPU_REPLICAS="2"
CPU_REQUESTS_MEMORY="1Gi"
CPU_REQUESTS_CPU="500m"
CPU_LIMITS_MEMORY="4Gi"
CPU_LIMITS_CPU="2000m"

# GPU Node configuration
GPU_INSTANCE_TYPES="g5.xlarge,g5.2xlarge,g5.4xlarge,g4dn.xlarge,p3.2xlarge"
GPU_NODE_GROUP_NAME="oriane-pipeline-worker-gpu-node"
GPU_MIN_NODES="0"
GPU_MAX_NODES="5"
GPU_DESIRED_NODES="1"
GPU_DISK_SIZE="200"
GPU_REPLICAS="1"
GPU_REQUESTS_MEMORY="4Gi"
GPU_REQUESTS_CPU="2000m"
GPU_LIMITS_MEMORY="16Gi"
GPU_LIMITS_CPU="8000m"

# Application configuration
API_PORT="8000"
WORKER_PORT="8001"
HPA_MIN_REPLICAS="2"
HPA_MAX_REPLICAS="20"
HPA_CPU_TARGET="70"
HPA_MEMORY_TARGET="80"

# Script control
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

<<<<<<< HEAD
=======
# Load Kubernetes environment configuration
load_k8s_env() {
    # Prefer .env.k8s located in the project root when running from source.
    # Fallback to the one installed in the global library directory when the
    # CLI is executed from its installed location.
    local k8s_env_file=""
    if [[ -f "${PROJECT_ROOT}/.env.k8s" ]]; then
        k8s_env_file="${PROJECT_ROOT}/.env.k8s"
    elif [[ -f "${LIB_DIR}/.env.k8s" ]]; then
        k8s_env_file="${LIB_DIR}/.env.k8s"
    fi

    if [[ -n "${k8s_env_file}" ]]; then
        info "Loading Kubernetes configuration from .env.k8s"
        # Parse .env.k8s safely
        while IFS='=' read -r key value; do
            # Skip comments and empty lines
            if [[ $key =~ ^[[:space:]]*# ]] || [[ -z "$key" ]]; then
                continue
            fi
            
            # Remove leading/trailing whitespace from key
            key=$(echo "$key" | xargs)
            
            # Remove quotes from value if present
            value=$(echo "$value" | sed 's/^"\|"$//g' | sed "s/^'\|'$//g")
            
            # Export the variable, ensuring GPU_INSTANCE_TYPES is handled correctly
            if [[ "$key" == "GPU_INSTANCE_TYPES" ]]; then
                export GPU_INSTANCE_TYPES="$value"
            else
                export "$key"="$value"
            fi
        done < "$k8s_env_file"
        success "Loaded Kubernetes environment variables from .env.k8s"
    else
        warn ".env.k8s not found in ${PROJECT_ROOT} or ${LIB_DIR}, using default Kubernetes configuration"
    fi
}
>>>>>>> feat/fix-aws-deploy-script-paths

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
    
    # Set defaults based on app name and .env.k8s values
    NAMESPACE="${NAMESPACE:-${APP_NAME}}"
    IMAGE_NAME="${IMAGE_NAME:-${APP_NAME}}"
    
    # Use .env.k8s values as defaults if available
    CPU_REPLICAS="${CPU_DESIRED_NODES:-${CPU_REPLICAS}}"
    GPU_REPLICAS="${GPU_DESIRED_NODES:-${GPU_REPLICAS}}"
    
    info "Configuration with .env.k8s defaults:"
    info "  App Name: ${APP_NAME}"
    info "  Namespace: ${NAMESPACE}"
    info "  Image Name: ${IMAGE_NAME}"
    info "  EKS Version: ${EKS_VERSION}"
    info "  CPU Replicas: ${CPU_REPLICAS} (Min: ${CPU_MIN_NODES}, Max: ${CPU_MAX_NODES})"
    info "  GPU Replicas: ${GPU_REPLICAS} (Min: ${GPU_MIN_NODES}, Max: ${GPU_MAX_NODES})"
    info "  CPU Instance Types: ${CPU_INSTANCE_TYPES}"
    info "  GPU Instance Types: ${GPU_INSTANCE_TYPES}"
    if [[ -n "${ALB_DOMAIN:-}" ]]; then
        info "  Domain: ${ALB_DOMAIN}"
    fi
    if [[ -n "${ALB_CERTIFICATE_ARN:-}" ]]; then
        info "  Certificate ARN: ${ALB_CERTIFICATE_ARN}"
    fi
    if [[ -n "${CLUSTER_NAME:-}" ]]; then
        info "  Cluster Name: ${CLUSTER_NAME}"
    fi
}

# Interactive configuration prompts
interactive_config() {
    if [[ "${NON_INTERACTIVE}" == "true" ]]; then
        return
    fi
    
    info "Kubernetes Configuration Generator"
    info "====================================="
    
    local input
    
    # Basic Application Configuration
    echo -n "Application name [${APP_NAME}]: "
    read -r input
    APP_NAME="${input:-${APP_NAME}}"
    
    echo -n "Kubernetes namespace [${NAMESPACE}]: "
    read -r input
    NAMESPACE="${input:-${NAMESPACE}}"
    
    echo -n "Docker image name [${IMAGE_NAME}]: "
    read -r input
    IMAGE_NAME="${input:-${IMAGE_NAME}}"
    
    # EKS Cluster Configuration
    echo -n "EKS cluster name [${CLUSTER_NAME}]: "
    read -r input
    CLUSTER_NAME="${input:-${CLUSTER_NAME}}"
    
    echo -n "EKS version [${EKS_VERSION}]: "
    read -r input
    EKS_VERSION="${input:-${EKS_VERSION}}"
    
    # ALB/Ingress Configuration
    echo -n "ALB domain [${ALB_DOMAIN}]: "
    read -r input
    ALB_DOMAIN="${input:-${ALB_DOMAIN}}"
    
    echo -n "ALB certificate ARN [${ALB_CERTIFICATE_ARN}]: "
    read -r input
    ALB_CERTIFICATE_ARN="${input:-${ALB_CERTIFICATE_ARN}}"
    
    # CPU Node Configuration
    echo -n "CPU instance types [${CPU_INSTANCE_TYPES}]: "
    read -r input
    CPU_INSTANCE_TYPES="${input:-${CPU_INSTANCE_TYPES}}"
    
    echo -n "CPU deployment replicas [${CPU_REPLICAS}]: "
    read -r input
    CPU_REPLICAS="${input:-${CPU_REPLICAS}}"
    
    echo -n "CPU min nodes [${CPU_MIN_NODES}]: "
    read -r input
    CPU_MIN_NODES="${input:-${CPU_MIN_NODES}}"
    
    echo -n "CPU max nodes [${CPU_MAX_NODES}]: "
    read -r input
    CPU_MAX_NODES="${input:-${CPU_MAX_NODES}}"
    
    echo -n "CPU disk size GB [${CPU_DISK_SIZE}]: "
    read -r input
    CPU_DISK_SIZE="${input:-${CPU_DISK_SIZE}}"
    
    # GPU Node Configuration
    echo -n "GPU instance types [${GPU_INSTANCE_TYPES}]: "
    read -r input
    GPU_INSTANCE_TYPES="${input:-${GPU_INSTANCE_TYPES}}"
    
    echo -n "GPU deployment replicas [${GPU_REPLICAS}]: "
    read -r input
    GPU_REPLICAS="${input:-${GPU_REPLICAS}}"
    
    echo -n "GPU min nodes [${GPU_MIN_NODES}]: "
    read -r input
    GPU_MIN_NODES="${input:-${GPU_MIN_NODES}}"
    
    echo -n "GPU max nodes [${GPU_MAX_NODES}]: "
    read -r input
    GPU_MAX_NODES="${input:-${GPU_MAX_NODES}}"
    
    echo -n "GPU disk size GB [${GPU_DISK_SIZE}]: "
    read -r input
    GPU_DISK_SIZE="${input:-${GPU_DISK_SIZE}}"
    
    # Application Ports
    echo -n "API service port [${API_PORT}]: "
    read -r input
    API_PORT="${input:-${API_PORT}}"
    
    echo -n "Worker port [${WORKER_PORT}]: "
    read -r input
    WORKER_PORT="${input:-${WORKER_PORT}}"
    
    # Build and Deploy Options
    if confirm "Build and push Docker image to ECR?" "n"; then
        BUILD_AND_PUSH=true
    fi
    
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

# Generate service.yaml
generate_service() {
    local k8s_dir="$(pwd)/kubernetes"
    local service_file="${k8s_dir}/service.yaml"
    
    info "Generating service configuration"
    
    cat > "${service_file}" << EOF
# =============================================================================
# Kubernetes Service for ${APP_NAME}
# =============================================================================
# Service configuration to expose the application
# Generated by Oriane DevOps CLI
# =============================================================================

apiVersion: v1
kind: Service
metadata:
  name: ${APP_NAME}-service
  namespace: ${NAMESPACE}
  labels:
    app: ${APP_NAME}
    component: service
spec:
  type: LoadBalancer
  ports:
  - port: 80
    targetPort: ${API_PORT}
    protocol: TCP
    name: http
  selector:
    app: ${APP_NAME}
    component: api
EOF
    
    success "Generated service: service.yaml"
}

# Generate configmap.yaml
generate_configmap() {
    local k8s_dir="$(pwd)/kubernetes"
    local configmap_file="${k8s_dir}/configmap.yaml"
    
    info "Generating ConfigMap configuration"
    
    cat > "${configmap_file}" << EOF
# =============================================================================
# Kubernetes ConfigMap for ${APP_NAME}
# =============================================================================
# Configuration data for the application
# Generated by Oriane DevOps CLI
# =============================================================================

apiVersion: v1
kind: ConfigMap
metadata:
  name: ${APP_NAME}-config
  namespace: ${NAMESPACE}
  labels:
    app: ${APP_NAME}
data:
  # Application configuration
  HOST: "0.0.0.0"
  PORT: "${API_PORT}"
  LOG_LEVEL: "INFO"
  LOG_FORMAT: "json"
  
  # CORS configuration
  BACKEND_CORS_ORIGINS: "http://localhost:3000,http://localhost:8080,http://localhost:5173"
  
  # API configuration
  API_V1_STR: "/api/v1"
  
  # Rate limiting
  RATE_LIMIT_REQUESTS: "100"
  RATE_LIMIT_WINDOW_SECONDS: "60"
  
  # Monitoring
  ENABLE_METRICS: "true"
  METRICS_PATH: "/metrics"
  METRICS_INCLUDE_IN_SCHEMA: "false"
EOF
    
    success "Generated ConfigMap: configmap.yaml"
}

# Generate secret.yaml
generate_secret() {
    local k8s_dir="$(pwd)/kubernetes"
    local secret_file="${k8s_dir}/secret.yaml"
    
    info "Generating Secret configuration"
    
    cat > "${secret_file}" << EOF
# =============================================================================
# Kubernetes Secret for ${APP_NAME}
# =============================================================================
# Sensitive configuration data for the application
# Generated by Oriane DevOps CLI
# =============================================================================
# NOTE: Update these values with actual secrets before deployment

apiVersion: v1
kind: Secret
metadata:
  name: ${APP_NAME}-secrets
  namespace: ${NAMESPACE}
  labels:
    app: ${APP_NAME}
type: Opaque
stringData:
  # Security configuration (UPDATE THESE VALUES)
  SECRET_KEY: "your-super-secret-key-change-this-in-production"
  API_KEY: "your-api-key-change-this-in-production"
  
  # JWT configuration
  ACCESS_TOKEN_EXPIRE_MINUTES: "30"
  REFRESH_TOKEN_EXPIRE_MINUTES: "10080"
  ALGORITHM: "HS256"
  
  # Database credentials (if applicable)
  DATABASE_URL: "postgresql://user:password@host:5432/database"
  
  # External service credentials
  AWS_ACCESS_KEY_ID: "your-aws-access-key"
  AWS_SECRET_ACCESS_KEY: "your-aws-secret-key"
  
  # Redis configuration
  REDIS_URL: "redis://localhost:6379/0"
  
  # MinIO configuration
  MINIO_ACCESS_KEY: "minioadmin"
  MINIO_SECRET_KEY: "minioadmin"
  
  # Vector database
  QDRANT_KEY: "your-qdrant-api-key"
EOF
    
    success "Generated Secret: secret.yaml"
}

# Generate deployment-gpu.yaml
generate_gpu_deployment() {
    local k8s_dir="$(pwd)/kubernetes"
    local gpu_deployment="${k8s_dir}/deployment-gpu.yaml"
    
    info "Generating GPU deployment configuration"
    
    cat > "${gpu_deployment}" << EOF
# =============================================================================
# Kubernetes Deployment for ${APP_NAME} - GPU Node (Worker)
# =============================================================================
# This deployment runs GPU-accelerated workloads on GPU nodes.
# Generated by Oriane DevOps CLI
# =============================================================================

apiVersion: apps/v1
kind: Deployment
metadata:
  name: ${APP_NAME}-worker-gpu
  namespace: ${NAMESPACE}
  labels:
    app: ${APP_NAME}
    component: worker-gpu
    tier: backend
spec:
  replicas: ${GPU_REPLICAS}
  selector:
    matchLabels:
      app: ${APP_NAME}
      component: worker-gpu
  template:
    metadata:
      labels:
        app: ${APP_NAME}
        component: worker-gpu
        tier: backend
    spec:
      # Schedule on GPU nodes
      nodeSelector:
        kubernetes.io/arch: amd64
        node.kubernetes.io/instance-type: "${GPU_INSTANCE_TYPES%%,*}"
      
      # GPU node affinity
      affinity:
        nodeAffinity:
          requiredDuringSchedulingIgnoredDuringExecution:
            nodeSelectorTerms:
            - matchExpressions:
              - key: "node.kubernetes.io/instance-type"
                operator: "In"
                values: ["${GPU_INSTANCE_TYPES//,/\", \"}"]
              - key: "kubernetes.io/arch"
                operator: "In"
                values: ["amd64"]
      
      # Service account for pod security
      serviceAccountName: ${APP_NAME}-sa
      
      # Security context
      securityContext:
        runAsNonRoot: true
        runAsUser: 1000
        fsGroup: 1000
      
      containers:
      - name: worker-gpu
        image: ${ECR_IMAGE_URI:-PLACEHOLDER_ECR_IMAGE_URI}
        imagePullPolicy: Always
        
        # Resource requirements for GPU nodes
        resources:
          requests:
            memory: "${GPU_REQUESTS_MEMORY}"
            cpu: "${GPU_REQUESTS_CPU}"
            nvidia.com/gpu: 1
          limits:
            memory: "${GPU_LIMITS_MEMORY}"
            cpu: "${GPU_LIMITS_CPU}"
            nvidia.com/gpu: 1
        
        # Environment variables
        env:
        - name: WORKER_HOST
          value: "0.0.0.0"
        - name: WORKER_PORT
          value: "${WORKER_PORT}"
        - name: LOG_LEVEL
          value: "info"
        - name: NODE_TYPE
          value: "gpu"
        - name: WORKER_MODE
          value: "true"
        - name: CUDA_VISIBLE_DEVICES
          value: "0"
        - name: NVIDIA_VISIBLE_DEVICES
          value: "all"
        - name: NVIDIA_DRIVER_CAPABILITIES
          value: "compute,utility"
        
        # Environment from ConfigMap and Secret
        envFrom:
        - configMapRef:
            name: ${APP_NAME}-config
        - secretRef:
            name: ${APP_NAME}-secrets
        
        # Ports
        ports:
        - containerPort: ${WORKER_PORT}
          name: worker
          protocol: TCP
        
        # Health checks
        livenessProbe:
          httpGet:
            path: /health
            port: ${WORKER_PORT}
            scheme: HTTP
          initialDelaySeconds: 60
          periodSeconds: 30
          timeoutSeconds: 10
          failureThreshold: 3
          successThreshold: 1
        
        readinessProbe:
          httpGet:
            path: /health
            port: ${WORKER_PORT}
            scheme: HTTP
          initialDelaySeconds: 30
          periodSeconds: 10
          timeoutSeconds: 5
          failureThreshold: 3
          successThreshold: 1
        
        # Volume mounts
        volumeMounts:
        - name: tmp-storage
          mountPath: /tmp
        - name: app-logs
          mountPath: /app/logs
        - name: gpu-cache
          mountPath: /app/cache
      
      # Volumes
      volumes:
      - name: tmp-storage
        emptyDir:
          sizeLimit: 2Gi
      - name: app-logs
        emptyDir:
          sizeLimit: 1Gi
      - name: gpu-cache
        emptyDir:
          sizeLimit: 10Gi
      
      # Restart policy
      restartPolicy: Always
      
      # Termination grace period
      terminationGracePeriodSeconds: 60
      
      # Tolerations for GPU nodes
      tolerations:
      - key: "nvidia.com/gpu"
        operator: "Exists"
        effect: "NoSchedule"
      - key: "gpu"
        operator: "Equal"
        value: "true"
        effect: "NoSchedule"
EOF
    
    success "Generated GPU deployment: deployment-gpu.yaml"
}

# Generate ingress.yaml with .env.k8s variables
generate_ingress() {
    local k8s_dir="$(pwd)/kubernetes"
    local ingress_file="${k8s_dir}/ingress.yaml"
    
    # Use domain from .env.k8s if available, otherwise use default
    local domain="${ALB_DOMAIN:-${APP_NAME}.example.com}"
    local cert_arn="${ALB_CERTIFICATE_ARN:-arn:aws:acm:region:account:certificate/cert-id}"
    
    info "Generating Ingress configuration"
    info "  Domain: ${domain}"
    info "  Certificate ARN: ${cert_arn}"
    
    cat > "${ingress_file}" << EOF
# =============================================================================
# Kubernetes Ingress for ${APP_NAME}
# =============================================================================
# Ingress configuration for external access with SSL/TLS
# Generated by Oriane DevOps CLI using .env.k8s variables
# =============================================================================

apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: ${APP_NAME}-ingress
  namespace: ${NAMESPACE}
  labels:
    app: ${APP_NAME}
  annotations:
    kubernetes.io/ingress.class: alb
    alb.ingress.kubernetes.io/scheme: internet-facing
    alb.ingress.kubernetes.io/target-type: ip
    alb.ingress.kubernetes.io/ssl-redirect: "443"
    alb.ingress.kubernetes.io/certificate-arn: "${cert_arn}"
    alb.ingress.kubernetes.io/listen-ports: '[{"HTTP": 80}, {"HTTPS": 443}]'
    alb.ingress.kubernetes.io/healthcheck-path: "/health"
    alb.ingress.kubernetes.io/healthcheck-interval-seconds: "15"
    alb.ingress.kubernetes.io/healthcheck-timeout-seconds: "5"
    alb.ingress.kubernetes.io/success-codes: "200"
    alb.ingress.kubernetes.io/healthy-threshold-count: "2"
    alb.ingress.kubernetes.io/unhealthy-threshold-count: "2"
    alb.ingress.kubernetes.io/load-balancer-attributes: |
      access_logs.s3.enabled=true,
      access_logs.s3.bucket=oriane-alb-logs,
      access_logs.s3.prefix=${APP_NAME},
      idle_timeout.timeout_seconds=60,
      routing.http2.enabled=true
spec:
  rules:
  - host: ${domain}
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: ${APP_NAME}-service
            port:
              number: 80
  tls:
  - hosts:
    - ${domain}
    secretName: ${APP_NAME}-tls
EOF
    
    success "Generated Ingress: ingress.yaml"
}

# Generate hpa.yaml
generate_hpa() {
    local k8s_dir="$(pwd)/kubernetes"
    local hpa_file="${k8s_dir}/hpa.yaml"
    
    info "Generating HorizontalPodAutoscaler configuration"
    
    cat > "${hpa_file}" << EOF
# =============================================================================
# Kubernetes HorizontalPodAutoscaler for ${APP_NAME}
# =============================================================================
# Auto-scaling configuration based on CPU and memory utilization
# Generated by Oriane DevOps CLI
# =============================================================================

apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: ${APP_NAME}-hpa
  namespace: ${NAMESPACE}
  labels:
    app: ${APP_NAME}
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: ${APP_NAME}-api
  minReplicas: ${HPA_MIN_REPLICAS}
  maxReplicas: ${HPA_MAX_REPLICAS}
  metrics:
  - type: Resource
    resource:
      name: cpu
      target:
        type: Utilization
        averageUtilization: ${HPA_CPU_TARGET}
  - type: Resource
    resource:
      name: memory
      target:
        type: Utilization
        averageUtilization: ${HPA_MEMORY_TARGET}
  behavior:
    scaleDown:
      stabilizationWindowSeconds: 300
      policies:
      - type: Percent
        value: 50
        periodSeconds: 60
    scaleUp:
      stabilizationWindowSeconds: 0
      policies:
      - type: Percent
        value: 100
        periodSeconds: 15
      - type: Pods
        value: 4
        periodSeconds: 15
      selectPolicy: Max
EOF
    
    success "Generated HPA: hpa.yaml"
}

# Generate namespace.yaml
generate_namespace() {
    local k8s_dir="$(pwd)/kubernetes"
    local namespace_file="${k8s_dir}/namespace.yaml"
    
    info "Generating Namespace configuration"
    
    cat > "${namespace_file}" << EOF
# =============================================================================
# Kubernetes Namespace for ${APP_NAME}
# =============================================================================
# Namespace definition for application isolation
# Generated by Oriane DevOps CLI
# =============================================================================

apiVersion: v1
kind: Namespace
metadata:
  name: ${NAMESPACE}
  labels:
    name: ${NAMESPACE}
    app: ${APP_NAME}
    managed-by: oriane-devops-cli
EOF
    
    success "Generated Namespace: namespace.yaml"
}

# Main function
main() {
    # Initialize script with common setup
    init_script "Kubernetes Config Generator" "Generate kubernetes/ directory with manifests" false
    
    # Load environment configuration chain (.env.k8s then .env.eks)
    load_env_chain "${PROJECT_ROOT}/.env.k8s" "${PROJECT_ROOT}/.env.eks"
    
    # Parse arguments
    parse_script_args "$@"
    
    # Auto-detect configuration
    auto_detect_config
    
    # Interactive configuration if not in non-interactive mode
    interactive_config
    
    # Create kubernetes directory
    create_kubernetes_directory
    
    # Generate all Kubernetes manifests
    generate_cpu_deployment
    generate_gpu_deployment
    generate_service
    generate_configmap
    generate_secret
    generate_ingress
    generate_hpa
    generate_namespace
    
    success "Kubernetes configuration generated successfully!"
    info "Generated files:"
    info "  - deployment-cpu.yaml (API deployment)"
    info "  - deployment-gpu.yaml (GPU worker deployment)"
    info "  - service.yaml (Service configuration)"
    info "  - configmap.yaml (Configuration data)"
    info "  - secret.yaml (Sensitive data)"
    info "  - ingress.yaml (Load balancer configuration with SSL)"
    info "  - hpa.yaml (Horizontal Pod Autoscaler)"
    info "  - namespace.yaml (Namespace definition)"
    
    # Execute additional actions if requested
    if [[ "${BUILD_AND_PUSH}" == "true" ]]; then
        info ""
        info "Building and pushing Docker image to ECR..."
        if "${SCRIPT_DIR}/push-ecr.sh" --tag "latest" --image-name "${IMAGE_NAME}" --non-interactive; then
            success "Docker image built and pushed successfully"
        else
            error "Failed to build and push Docker image"
            info "You can manually run: oriane-aws-cli push-ecr"
        fi
    fi
    
    if [[ "${DEPLOY_AFTER_GENERATE}" == "true" ]]; then
        info ""
        info "Deploying to EKS cluster..."
        if "${SCRIPT_DIR}/deploy-eks.sh" --non-interactive; then
            success "EKS deployment completed successfully"
        else
            error "Failed to deploy to EKS cluster"
            info "You can manually run: oriane-aws-cli deploy-eks"
        fi
    fi
    
    if [[ "${BUILD_AND_PUSH}" == "false" && "${DEPLOY_AFTER_GENERATE}" == "false" ]]; then
        info ""
        info "Next steps:"
        info "1. Review and customize the generated manifests in kubernetes/"
        info "2. Update secret values in kubernetes/secret.yaml"
        info "3. Build and push your Docker image: oriane-aws-cli push-ecr"
        info "4. Deploy to EKS: oriane-aws-cli deploy-eks"
    fi
}

# Run main function with all arguments
main "$@"
