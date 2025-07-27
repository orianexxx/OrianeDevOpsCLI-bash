#!/bin/bash

# =============================================================================
# EKS Node Groups Creation Script - Oriane Cloud SDK
# =============================================================================
# Creates CPU and GPU node groups for the EKS cluster.
# Handles AMI selection, scaling configuration, and NVIDIA device plugin.
#
# Features:
# - Creates separate CPU and GPU node groups
# - Configurable instance types and scaling parameters
# - Automatic GPU AMI selection with fallback logic
# - NVIDIA device plugin installation
# - Dry-run mode support
#
# Usage:
#   ./eks-create-nodegroups.sh [--dry-run]
#
# Environment Variables Required:
#   CLUSTER_NAME, AWS_REGION, CPU_NODE_GROUP_NAME, GPU_NODE_GROUP_NAME
#   CPU_INSTANCE_TYPES, GPU_INSTANCE_TYPES, EKS_VERSION, AMI_FAMILY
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
            echo "Creates EKS node groups using configuration from .env file"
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
            CPU_NODE_GROUP_NAME="oriane-pipeline-api-cpu-node"
            GPU_NODE_GROUP_NAME="oriane-pipeline-worker-gpu-node"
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
            CPU_NODE_GROUP_NAME="oriane-pipeline-api-cpu-node"
            GPU_NODE_GROUP_NAME="oriane-pipeline-worker-gpu-node"
        else
            source "$ENV_FILE"
        fi
    else
        [[ -f "$ENV_FILE" ]] || { error ".env not found in current directory"; }
        source "$ENV_FILE"
    fi
    
    # Set default values if not provided in .env
    AMI_FAMILY="${AMI_FAMILY:-AmazonLinux2023}"
    GPU_INSTANCE_TYPES="${GPU_INSTANCE_TYPES:-g5.xlarge,g5.2xlarge,g4dn.xlarge,g4dn.2xlarge}"
    CPU_INSTANCE_TYPES="${CPU_INSTANCE_TYPES:-c6g.large,c6g.xlarge,c6g.2xlarge}"
    GPU_MIN_NODES="${GPU_MIN_NODES:-0}"
    GPU_MAX_NODES="${GPU_MAX_NODES:-5}"
    GPU_DESIRED_NODES="${GPU_DESIRED_NODES:-1}"
    CPU_MIN_NODES="${CPU_MIN_NODES:-2}"
    CPU_MAX_NODES="${CPU_MAX_NODES:-10}"
    CPU_DESIRED_NODES="${CPU_DESIRED_NODES:-3}"
    GPU_DISK_SIZE="${GPU_DISK_SIZE:-200}"
    CPU_DISK_SIZE="${CPU_DISK_SIZE:-80}"
    
    # Set node group names based on cluster name if not provided
    if [[ -z "${CPU_NODE_GROUP_NAME:-}" ]]; then
        CPU_NODE_GROUP_NAME="${CLUSTER_NAME%-*}-cpu-nodes"
    fi
    if [[ -z "${GPU_NODE_GROUP_NAME:-}" ]]; then
        GPU_NODE_GROUP_NAME="${CLUSTER_NAME%-*}-gpu-nodes"
    fi
}

# Validate required environment variables
validate_environment() {
    if [[ -z "${CLUSTER_NAME:-}" || -z "${AWS_REGION:-}" || -z "${CPU_NODE_GROUP_NAME:-}" || -z "${GPU_NODE_GROUP_NAME:-}" ]]; then
        error "Required environment variables missing. Please check your .env file."
        error "Required: CLUSTER_NAME, AWS_REGION, CPU_NODE_GROUP_NAME, GPU_NODE_GROUP_NAME"
        exit 1
    fi
}

# Get GPU AMI ID with fallback logic
get_gpu_ami() {
    if [[ "$DRY_RUN" == "true" ]]; then
        GPU_AMI_ID="ami-0123456789abcdef0"
        echo "[DRY-RUN] Would query AWS SSM for GPU AMI ID. Using dummy value: $GPU_AMI_ID"
        return
    fi

    # Build the correct SSM parameter path based on AMI_FAMILY
    if [[ "$AMI_FAMILY" == "AmazonLinux2023" ]]; then
        SSM_PATH="/aws/service/eks/optimized-ami/1.33/amazon-linux-2023-gpu/recommended/image_id"
    elif [[ "$EKS_VERSION" == "1.32" ]]; then
        SSM_PATH="/aws/service/eks/optimized-ami/1.32/amazon-linux-2-gpu/recommended/image_id"
    else
        SSM_PATH="/aws/service/eks/optimized-ami/${EKS_VERSION}/amazon-linux-2-gpu/recommended/image_id"
    fi
    
    info "Querying SSM parameter: $SSM_PATH"
    GPU_AMI_ID=$(aws ssm get-parameters \
      --names "$SSM_PATH" \
      --query 'Parameters[0].Value' --output text 2>/dev/null || echo "None")
    
    info "Retrieved GPU AMI ID: $GPU_AMI_ID"

    # Fallback logic if AL2023 GPU AMI is not available
    if [[ -z "$GPU_AMI_ID" || "$GPU_AMI_ID" == "None" ]]; then
        if [[ "$AMI_FAMILY" == "AmazonLinux2023" ]]; then
            info "AL2023 GPU AMI not available for EKS ${EKS_VERSION}, falling back to AL2 GPU AMI"
            AMI_FAMILY="AmazonLinux2"
            SSM_PATH="/aws/service/eks/optimized-ami/1.32/amazon-linux-2-gpu/recommended/image_id"
            info "Querying fallback SSM parameter: $SSM_PATH"
            GPU_AMI_ID=$(aws ssm get-parameters \
              --names "$SSM_PATH" \
              --query 'Parameters[0].Value' --output text 2>/dev/null || echo "None")
            info "Retrieved fallback GPU AMI ID: $GPU_AMI_ID"
            
            if [[ -z "$GPU_AMI_ID" || "$GPU_AMI_ID" == "None" ]]; then
                error "No GPU AMI ID found for fallback AL2 either. Please check your AWS configuration."
            fi
        elif [[ "$GPU_AMI_ID" == "None" ]]; then
            error "No GPU AMI ID found for EKS version ${EKS_VERSION} with AMI family ${AMI_FAMILY}. This combination may not be supported yet."
        else
            error "Failed to retrieve GPU AMI ID. Please verify your AWS credentials and permissions."
        fi
    fi

    info "Using GPU AMI ID: $GPU_AMI_ID for EKS version ${EKS_VERSION}"
}

# Create CPU and GPU node groups
create_node_groups() {
    # Convert comma-separated instance types to array
    IFS=',' read -ra CPU_TYPES <<< "$CPU_INSTANCE_TYPES"
    IFS=',' read -ra GPU_TYPES <<< "$GPU_INSTANCE_TYPES"
    
    if [[ "$DRY_RUN" == "true" ]]; then
        echo "[DRY-RUN] Would check if CPU node group exists: eksctl get nodegroup --cluster '$CLUSTER_NAME' --name '$CPU_NODE_GROUP_NAME' --region '$AWS_REGION'"
        echo "[DRY-RUN] Would create CPU node group: eksctl create nodegroup --cluster '$CLUSTER_NAME' --name '$CPU_NODE_GROUP_NAME' --region '$AWS_REGION' --node-type '${CPU_TYPES[0]}' --nodes $CPU_DESIRED_NODES --nodes-min $CPU_MIN_NODES --nodes-max $CPU_MAX_NODES --node-volume-size $CPU_DISK_SIZE --node-ami-family '$AMI_FAMILY' --managed"
        echo "[DRY-RUN] Would check if GPU node group exists: eksctl get nodegroup --cluster '$CLUSTER_NAME' --name '$GPU_NODE_GROUP_NAME' --region '$AWS_REGION'"
        echo "[DRY-RUN] Would create GPU node group: eksctl create nodegroup --cluster '$CLUSTER_NAME' --name '$GPU_NODE_GROUP_NAME' --region '$AWS_REGION' --node-type '${GPU_TYPES[0]}' --nodes $GPU_DESIRED_NODES --nodes-min $GPU_MIN_NODES --nodes-max $GPU_MAX_NODES --node-volume-size $GPU_DISK_SIZE --node-ami-family '$AMI_FAMILY' --node-ami '$GPU_AMI_ID' --managed --node-labels 'nodeType=gpu,workload=video-processing'"
        echo "[DRY-RUN] Would check for NVIDIA device plugin: kubectl get daemonset -n kube-system nvidia-device-plugin-daemonset"
        echo "[DRY-RUN] Would apply NVIDIA device plugin: kubectl apply -f https://raw.githubusercontent.com/NVIDIA/k8s-device-plugin/v0.14.5/nvidia-device-plugin.yml"
        success "Node groups would be created"
        return
    fi

    # Create CPU node group
    if ! eksctl get nodegroup --cluster "$CLUSTER_NAME" --name "$CPU_NODE_GROUP_NAME" --region "$AWS_REGION" 2>/dev/null; then
        info "Creating CPU node group with instance types: ${CPU_INSTANCE_TYPES}"
        info "CPU scaling: min=${CPU_MIN_NODES}, max=${CPU_MAX_NODES}, desired=${CPU_DESIRED_NODES}"
        
        # Build CPU node group command
        # Use instance-types if multiple types specified, otherwise use node-type
        if [[ ${#CPU_TYPES[@]} -gt 1 ]]; then
            CPU_NODEGROUP_CMD="eksctl create nodegroup \\
                --cluster '$CLUSTER_NAME' \\
                --name '$CPU_NODE_GROUP_NAME' \\
                --region '$AWS_REGION' \\
                --instance-types ${CPU_INSTANCE_TYPES} \\
                --nodes $CPU_DESIRED_NODES \\
                --nodes-min $CPU_MIN_NODES \\
                --nodes-max $CPU_MAX_NODES \\
                --node-volume-size $CPU_DISK_SIZE \\
                --node-ami-family '$AMI_FAMILY' \\
                --managed"
        else
            CPU_NODEGROUP_CMD="eksctl create nodegroup \\
                --cluster '$CLUSTER_NAME' \\
                --name '$CPU_NODE_GROUP_NAME' \\
                --region '$AWS_REGION' \\
                --node-type '${CPU_TYPES[0]}' \\
                --nodes $CPU_DESIRED_NODES \\
                --nodes-min $CPU_MIN_NODES \\
                --nodes-max $CPU_MAX_NODES \\
                --node-volume-size $CPU_DISK_SIZE \\
                --node-ami-family '$AMI_FAMILY' \\
                --managed"
        fi
        
        eval "$CPU_NODEGROUP_CMD"
        success "CPU node group '$CPU_NODE_GROUP_NAME' created"
    else
        success "CPU node group '$CPU_NODE_GROUP_NAME' already exists"
    fi

    # Create GPU node group
    if ! eksctl get nodegroup --cluster "$CLUSTER_NAME" --name "$GPU_NODE_GROUP_NAME" --region "$AWS_REGION" 2>/dev/null; then
        info "Creating GPU node group with instance types: ${GPU_INSTANCE_TYPES}"
        info "GPU scaling: min=${GPU_MIN_NODES}, max=${GPU_MAX_NODES}, desired=${GPU_DESIRED_NODES}"
        info "Using AMI: $GPU_AMI_ID"
        
        # Build GPU node group command
        # Use instance-types if multiple types specified, otherwise use node-type
        if [[ ${#GPU_TYPES[@]} -gt 1 ]]; then
            GPU_NODEGROUP_CMD="eksctl create nodegroup \\
                --cluster '$CLUSTER_NAME' \\
                --name '$GPU_NODE_GROUP_NAME' \\
                --region '$AWS_REGION' \\
                --instance-types ${GPU_INSTANCE_TYPES} \\
                --nodes $GPU_DESIRED_NODES \\
                --nodes-min $GPU_MIN_NODES \\
                --nodes-max $GPU_MAX_NODES \\
                --node-volume-size $GPU_DISK_SIZE \\
                --node-ami-family '$AMI_FAMILY' \\
                --node-ami '$GPU_AMI_ID' \\
                --managed"
        else
            GPU_NODEGROUP_CMD="eksctl create nodegroup \\
                --cluster '$CLUSTER_NAME' \\
                --name '$GPU_NODE_GROUP_NAME' \\
                --region '$AWS_REGION' \\
                --node-type '${GPU_TYPES[0]}' \\
                --nodes $GPU_DESIRED_NODES \\
                --nodes-min $GPU_MIN_NODES \\
                --nodes-max $GPU_MAX_NODES \\
                --node-volume-size $GPU_DISK_SIZE \\
                --node-ami-family '$AMI_FAMILY' \\
                --node-ami '$GPU_AMI_ID' \\
                --managed"
        fi
        
        # Add GPU-specific labels
        GPU_NODEGROUP_CMD+=" --node-labels 'nodeType=gpu,workload=video-processing'"
        
        # For AL2 AMI with EKS 1.33, we need to use a config file approach
        if [[ "$AMI_FAMILY" == "AmazonLinux2" && "$EKS_VERSION" == "1.33" ]]; then
            info "Using AL2 AMI with EKS 1.33 requires config file approach"
            # Create a temporary config file for the nodegroup
            cat > /tmp/gpu-nodegroup.yaml << EOF
apiVersion: eksctl.io/v1alpha5
kind: ClusterConfig
metadata:
  name: $CLUSTER_NAME
  region: $AWS_REGION
  version: "$EKS_VERSION"
managedNodeGroups:
  - name: $GPU_NODE_GROUP_NAME
    instanceTypes: [$(echo $GPU_INSTANCE_TYPES | sed 's/,/", "/g' | sed 's/^/"/' | sed 's/$/"/')
    minSize: $GPU_MIN_NODES
    maxSize: $GPU_MAX_NODES
    desiredCapacity: $GPU_DESIRED_NODES
    volumeSize: $GPU_DISK_SIZE
    ami: $GPU_AMI_ID
    amiFamily: $AMI_FAMILY
    labels:
      nodeType: gpu
      workload: video-processing
    overrideBootstrapCommand: |
      #!/bin/bash
      /etc/eks/bootstrap.sh $CLUSTER_NAME
EOF
            eksctl create nodegroup -f /tmp/gpu-nodegroup.yaml
            rm -f /tmp/gpu-nodegroup.yaml
        else
            eval "$GPU_NODEGROUP_CMD"
        fi
        success "GPU node group '$GPU_NODE_GROUP_NAME' created"
    else
        success "GPU node group '$GPU_NODE_GROUP_NAME' already exists"
    fi
    
    # Apply Nvidia device plugin if not already present
    if ! kubectl get daemonset -n kube-system nvidia-device-plugin-daemonset 2>/dev/null; then
        info "Applying NVIDIA device plugin DaemonSet..."
        kubectl apply -f https://raw.githubusercontent.com/NVIDIA/k8s-device-plugin/v0.14.5/nvidia-device-plugin.yml
        success "NVIDIA device plugin applied"
    else
        success "NVIDIA device plugin already exists"
    fi
}

main() {
    init_script "EKS Node Groups Creation" "Creates CPU and GPU node groups for video processing workloads" "false"
    
    if [[ "$DRY_RUN" == "true" ]]; then
        info "Running in DRY-RUN mode - no actual AWS calls will be made"
    fi
    
    load_env_config
    validate_environment
    require_commands eksctl aws kubectl
    
    get_gpu_ami
    create_node_groups
    
    success "EKS node groups creation process completed!"
}

# Execute main function
main "$@"
