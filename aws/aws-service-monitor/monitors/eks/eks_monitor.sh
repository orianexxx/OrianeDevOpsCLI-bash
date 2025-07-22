#!/bin/bash

# EKS Monitor Script
# Monitors Amazon EKS clusters using AWS CLI

set -euo pipefail

# Configuration
OUTPUT_FORMAT=${OUTPUT_FORMAT:-"json"}
AWS_REGION=${AWS_REGION:-"us-east-1"}
LOG_LEVEL=${LOG_LEVEL:-"INFO"}

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging function
log() {
    local level="$1"
    shift
    echo -e "[$(date +'%Y-%m-%d %H:%M:%S')] [${level}] $*" >&2
}

log_info() { log "INFO" "$@"; }
log_error() { log "ERROR" "${RED}$*${NC}"; }
log_warn() { log "WARN" "${YELLOW}$*${NC}"; }

# Check if AWS CLI is installed
check_aws_cli() {
    if ! command -v aws &> /dev/null; then
        log_error "AWS CLI is not installed. Please install it first."
        exit 1
    fi
}

# Extract CPU/GPU info from instance type
get_instance_type_info() {
    local instance_type="$1"
    local cpu="unknown"
    local gpu=0
    
    # Basic instance type parsing (simplified)
    case "$instance_type" in
        t3.micro) cpu="2" ;;
        t3.small) cpu="2" ;;
        t3.medium) cpu="2" ;;
        t3.large) cpu="2" ;;
        m5.large) cpu="2" ;;
        m5.xlarge) cpu="4" ;;
        m5.2xlarge) cpu="8" ;;
        c5.large) cpu="2" ;;
        c5.xlarge) cpu="4" ;;
        g4dn.*) cpu="4"; gpu=1 ;;
        p3.*) cpu="4"; gpu=1 ;;
        *) cpu="unknown" ;;
    esac
    
    echo "{\"vCPU\":${cpu},\"GPU\":${gpu}}"
}

# List all EKS clusters
list_eks_clusters() {
    log_info "Listing EKS clusters..."
    aws eks list-clusters --region "$AWS_REGION" --output json --query 'clusters[]' 2>/dev/null || {
        log_error "Failed to list EKS clusters"
        echo "[]"
    }
}

# Get cluster details
get_cluster_details() {
    local cluster_name="$1"
    log_info "Getting details for cluster: $cluster_name"
    
    aws eks describe-cluster --name "$cluster_name" --region "$AWS_REGION" --output json --query 'cluster.{version:version,status:status,endpoint:endpoint,resourcesVpcConfig:resourcesVpcConfig}' 2>/dev/null || {
        log_error "Failed to get cluster details for $cluster_name"
        echo "{}"
    }
}

# Get node groups for a cluster
get_node_groups() {
    local cluster_name="$1"
    log_info "Getting node groups for cluster: $cluster_name"
    
    local nodegroups
    nodegroups=$(aws eks list-nodegroups --cluster-name "$cluster_name" --region "$AWS_REGION" --output json --query 'nodegroups[]' 2>/dev/null || echo "[]")
    
    if [ "$nodegroups" = "[]" ]; then
        echo "[]"
        return
    fi
    
    local nodegroup_details="[]"
    
    # Process each nodegroup
    echo "$nodegroups" | jq -r '.[]' | while read -r nodegroup; do
        if [ -n "$nodegroup" ]; then
            get_nodegroup_info "$cluster_name" "$nodegroup"
        fi
    done | jq -s '.'
}

# Get detailed info for a specific nodegroup
get_nodegroup_info() {
    local cluster_name="$1"
    local nodegroup_name="$2"
    
    log_info "Getting nodegroup info: $nodegroup_name"
    
    local nodegroup_data
    nodegroup_data=$(aws eks describe-nodegroup --cluster-name "$cluster_name" --nodegroup-name "$nodegroup_name" --region "$AWS_REGION" --output json --query 'nodegroup.{name:nodegroupName,instanceTypes:instanceTypes,scalingConfig:scalingConfig}' 2>/dev/null || echo "{}")
    
    if [ "$nodegroup_data" = "{}" ]; then
        echo "{\"name\":\"$nodegroup_name\",\"error\":\"Failed to retrieve nodegroup info\"}"
        return
    fi
    
    # Extract instance types and add CPU/GPU info
    local instance_types
    instance_types=$(echo "$nodegroup_data" | jq -r '.instanceTypes[]?' 2>/dev/null || echo "")
    
    local instance_info="{}"
    if [ -n "$instance_types" ]; then
        local info_array="[]"
        while IFS= read -r instance_type; do
            if [ -n "$instance_type" ] && [ "$instance_type" != "null" ]; then
                local type_info
                type_info=$(get_instance_type_info "$instance_type")
                info_array=$(echo "$info_array" | jq --arg type "$instance_type" --argjson info "$type_info" '. + [{($type): $info}]')
            fi
        done <<< "$instance_types"
        instance_info=$(echo "$info_array" | jq 'add // {}')
    fi
    
    # Combine nodegroup data with instance type info
    echo "$nodegroup_data" | jq --argjson instance_info "$instance_info" '. + {"instance_types_info": $instance_info}'
}

# Monitor cluster resource usage (basic metrics)
get_cluster_metrics() {
    local cluster_name="$1"
    log_info "Getting basic metrics for cluster: $cluster_name"
    
    # Get basic cluster status and node count
    local cluster_status
    cluster_status=$(aws eks describe-cluster --name "$cluster_name" --region "$AWS_REGION" --output json --query 'cluster.status' 2>/dev/null || echo '"unknown"')
    
    # Count nodes across all nodegroups
    local total_nodes=0
    local nodegroups
    nodegroups=$(aws eks list-nodegroups --cluster-name "$cluster_name" --region "$AWS_REGION" --output json --query 'nodegroups[]' 2>/dev/null || echo "[]")
    
    if [ "$nodegroups" != "[]" ]; then
        while IFS= read -r nodegroup; do
            if [ -n "$nodegroup" ] && [ "$nodegroup" != "null" ]; then
                local desired_size
                desired_size=$(aws eks describe-nodegroup --cluster-name "$cluster_name" --nodegroup-name "$nodegroup" --region "$AWS_REGION" --output json --query 'nodegroup.scalingConfig.desiredSize' 2>/dev/null || echo "0")
                total_nodes=$((total_nodes + desired_size))
            fi
        done <<< "$(echo "$nodegroups" | jq -r '.[]')"
    fi
    
    echo "{\"cluster_status\":$cluster_status,\"total_nodes\":$total_nodes}"
}

# Main monitoring function
monitor_eks() {
    local timestamp
    timestamp=$(date -u +"%Y-%m-%dT%H:%M:%S.%3NZ")
    
    log_info "Starting EKS monitoring at $timestamp"
    
    # Get list of clusters
    local clusters
    clusters=$(list_eks_clusters)
    
    if [ "$clusters" = "[]" ]; then
        log_warn "No EKS clusters found in region $AWS_REGION"
        echo "{\"timestamp\":\"$timestamp\",\"region\":\"$AWS_REGION\",\"clusters\":[],\"message\":\"No clusters found\"}"
        return
    fi
    
    local results="[]"
    
    # Process each cluster
    echo "$clusters" | jq -r '.[]' | while read -r cluster_name; do
        if [ -n "$cluster_name" ] && [ "$cluster_name" != "null" ]; then
            log_info "Processing cluster: $cluster_name"
            
            local cluster_info
            cluster_info=$(get_cluster_details "$cluster_name")
            
            local node_groups
            node_groups=$(get_node_groups "$cluster_name")
            
            local metrics
            metrics=$(get_cluster_metrics "$cluster_name")
            
            local cluster_result
            cluster_result=$(jq -n \
                --arg timestamp "$timestamp" \
                --arg cluster_name "$cluster_name" \
                --arg region "$AWS_REGION" \
                --argjson cluster_info "$cluster_info" \
                --argjson node_groups "$node_groups" \
                --argjson metrics "$metrics" \
                '{
                    timestamp: $timestamp,
                    region: $region,
                    cluster_name: $cluster_name,
                    cluster_info: $cluster_info,
                    node_groups: $node_groups,
                    metrics: $metrics
                }')
            
            echo "$cluster_result"
        fi
    done | jq -s '.'
}

# Output results
output_results() {
    local data="$1"
    
    case "$OUTPUT_FORMAT" in
        "csv")
            # For CSV, we'd need to flatten the JSON structure
            echo "$data" | jq -r '(.[0] | keys_unsorted) as $keys | $keys, map([.[ $keys[] ]])[] | @csv'
            ;;
        "json"|*)
            echo "$data" | jq '.'
            ;;
    esac
}

# Main function
main() {
    check_aws_cli
    
    log_info "EKS Monitor started"
    log_info "Region: $AWS_REGION"
    log_info "Output format: $OUTPUT_FORMAT"
    
    local results
    results=$(monitor_eks)
    
    output_results "$results"
    
    log_info "EKS monitoring completed"
}

# Run main function if script is executed directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
