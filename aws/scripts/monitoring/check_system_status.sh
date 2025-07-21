#!/bin/bash

# Oriane DevOps CLI - AWS System Status Monitoring
# Provides comprehensive monitoring of AWS resources

# Source common utilities if available
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_UTILS="${SCRIPT_DIR}/../utils/common.sh"
if [[ -f "$COMMON_UTILS" ]]; then
    source "$COMMON_UTILS"
else
    # Basic logging functions if common utils not available
    info() { echo "[INFO] $*"; }
    warn() { echo "[WARN] $*" >&2; }
    error() { echo "[ERROR] $*" >&2; }
    success() { echo "[SUCCESS] $*"; }
fi

# Function to check AWS CLI availability
check_aws_cli() {
    if ! command -v aws &> /dev/null; then
        error "AWS CLI is not installed or not in PATH"
        return 1
    fi
    
    # Test AWS credentials
    if ! aws sts get-caller-identity &> /dev/null; then
        error "AWS credentials not configured. Run 'aws configure' first"
        return 1
    fi
    
    return 0
}

# Function to describe EC2 instances
check_ec2_instances() {
    info "Checking EC2 Instances..."
    echo "==========================================="
    
    local instances
    instances=$(aws ec2 describe-instances \
        --query 'Reservations[*].Instances[*].{Instance:InstanceId,Type:InstanceType,State:State.Name,Name:Tags[?Key==`Name`]|[0].Value,LaunchTime:LaunchTime}' \
        --output table 2>/dev/null)
    
    if [[ $? -eq 0 ]]; then
        if [[ -n "$instances" && "$instances" != *"None"* ]]; then
            echo "$instances"
        else
            warn "No EC2 instances found in this region"
        fi
    else
        error "Failed to retrieve EC2 instances. Check your AWS credentials and region"
    fi
    echo
}

# Function to check EKS clusters
check_eks_clusters() {
    info "Checking EKS Clusters..."
    echo "==========================================="
    
    local clusters
    clusters=$(aws eks list-clusters --query 'clusters[]' --output text 2>/dev/null)
    
    if [[ $? -eq 0 ]]; then
        if [[ -n "$clusters" ]]; then
            for cluster in $clusters; do
                echo "Cluster: $cluster"
                aws eks describe-cluster --name "$cluster" \
                    --query 'cluster.{Status:status,Version:version,Endpoint:endpoint,CreatedAt:createdAt}' \
                    --output table 2>/dev/null
                echo
            done
        else
            warn "No EKS clusters found in this region"
        fi
    else
        error "Failed to retrieve EKS clusters. Check your AWS credentials and permissions"
    fi
}

# Function to describe running ECS services
check_ecs_services() {
    info "Checking ECS Services..."
    echo "==========================================="
    
    local clusters
    clusters=$(aws ecs list-clusters --query 'clusterArns[]' --output text 2>/dev/null)
    
    if [[ $? -ne 0 ]]; then
        error "Failed to retrieve ECS clusters. Check your AWS credentials and permissions"
        return 1
    fi
    
    if [[ -z "$clusters" ]]; then
        warn "No ECS clusters found in this region"
        return 0
    fi
    
    for cluster in $clusters; do
        local cluster_name
        cluster_name=$(basename "$cluster")
        echo "ECS Cluster: $cluster_name"
        echo "-------------------------------------------"
        
        local services
        services=$(aws ecs list-services --cluster "$cluster" --query 'serviceArns[]' --output text 2>/dev/null)
        
        if [[ -n "$services" ]]; then
            for service in $services; do
                aws ecs describe-services --cluster "$cluster" --services "$service" \
                    --query 'services[0].{ServiceName:serviceName,Status:status,TaskDefinition:taskDefinition,RunningCount:runningCount,PendingCount:pendingCount,DesiredCount:desiredCount}' \
                    --output table 2>/dev/null
            done
        else
            warn "No services found in cluster: $cluster_name"
        fi
        echo
    done
}

# Main execution
main() {
    local service_type="${1:-}"
    
    # Filter out non-interactive flag and other CLI flags
    local filtered_args=()
    for arg in "$@"; do
        case "$arg" in
            --non-interactive|--debug|--force|--yes)
                # Skip CLI flags
                continue
                ;;
            *)
                filtered_args+=("$arg")
                ;;
        esac
    done
    
    # Use first filtered argument or default to 'all'
    if [[ ${#filtered_args[@]} -gt 0 ]]; then
        service_type="${filtered_args[0]}"
    else
        service_type="all"
        info "No service type specified, defaulting to 'all'"
    fi
    
    # Check if AWS CLI is available and configured
    if ! check_aws_cli; then
        exit 1
    fi
    
    # Get current AWS region
    local current_region
    current_region=$(aws configure get region 2>/dev/null || echo "us-east-1")
    info "Monitoring AWS resources in region: $current_region"
    echo
    
    # Check the AWS systems based on choice
    case "$service_type" in
        "ec2")
            check_ec2_instances
            ;;
        "eks")
            check_eks_clusters
            ;;
        "ecs")
            check_ecs_services
            ;;
        "all")
            check_ec2_instances
            check_eks_clusters
            check_ecs_services
            ;;
        *)
            error "Invalid service type: $service_type"
            echo "Usage: $0 {ec2|eks|ecs|all}"
            echo
            echo "Options:"
            echo "  ec2  - Monitor EC2 instances"
            echo "  eks  - Monitor EKS clusters"
            echo "  ecs  - Monitor ECS services"
            echo "  all  - Monitor all services"
            exit 1
            ;;
    esac
    
    success "System status check completed for: $service_type"
}

# Run main function with all arguments
main "$@"

