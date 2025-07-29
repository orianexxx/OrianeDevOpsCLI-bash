#!/bin/bash

# Oriane DevOps CLI - IAM EKS Permissions Management
# Manages IAM user permissions for EKS deployments

# Source common utilities
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$(dirname "$SCRIPT_DIR")")"
source "${PROJECT_ROOT}/scripts/utils/common.sh" || {
    echo "Error: Could not load common utilities" >&2
    exit 1
}

# Configuration
IAM_USER=""
CLUSTER_NAME=""
REGION="us-east-1"
NON_INTERACTIVE=false
DRY_RUN=false

# Required EKS permissions for deployment
EKS_PERMISSIONS=(
    "eks:DescribeCluster"
    "eks:DescribeClusterVersions"
    "eks:DescribeNodegroup"
    "eks:DescribeUpdate"
    "eks:ListClusters"
    "eks:ListNodegroups"
    "eks:ListUpdates"
)

# Additional permissions for comprehensive EKS management
ADDITIONAL_PERMISSIONS=(
    "ec2:DescribeInstances"
    "ec2:DescribeSecurityGroups"
    "ec2:DescribeSubnets"
    "ec2:DescribeVpcs"
    "iam:GetRole"
    "iam:ListAttachedRolePolicies"
    "iam:ListRolePolicies"
)

# Kubernetes deployment permissions
K8S_PERMISSIONS=(
    "eks:AccessKubernetesApi"
    "eks:DescribeAccessEntry"
    "eks:ListAccessEntries"
)

usage() {
    cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Manage IAM permissions for EKS deployments.

OPTIONS:
    --user USER             IAM user to manage permissions for
    --cluster CLUSTER       EKS cluster name
    --region REGION         AWS region (default: us-east-1)
    --non-interactive       Run without prompts
    --dry-run              Show what would be done without making changes
    --help, -h             Show this help message

EXAMPLES:
    # Interactive mode
    $(basename "$0")
    
    # Grant permissions to specific user for specific cluster
    $(basename "$0") --user OrianeExtractor --cluster oriane-cluster
    
    # Dry run to see what permissions would be granted
    $(basename "$0") --user OrianeExtractor --cluster oriane-cluster --dry-run

ENVIRONMENT VARIABLES:
    AWS_REGION            Default AWS region
    AWS_PROFILE           AWS profile to use
    
EOF
}

# Function to check if IAM user exists
check_iam_user() {
    local user="$1"
    info "Checking if IAM user '$user' exists..."
    
    if aws iam get-user --user-name "$user" >/dev/null 2>&1; then
        success "IAM user '$user' exists"
        return 0
    else
        error "IAM user '$user' does not exist"
        return 1
    fi
}

# Function to check if EKS cluster exists
check_eks_cluster() {
    local cluster="$1"
    local region="$2"
    
    info "Checking if EKS cluster '$cluster' exists in region '$region'..."
    
    if aws eks describe-cluster --name "$cluster" --region "$region" >/dev/null 2>&1; then
        success "EKS cluster '$cluster' exists in region '$region'"
        return 0
    else
        error "EKS cluster '$cluster' does not exist in region '$region'"
        return 1
    fi
}

# Function to get current user permissions
get_current_permissions() {
    local user="$1"
    
    info "Getting current permissions for user '$user'..."
    
    # Get attached policies
    local attached_policies
    attached_policies=$(aws iam list-attached-user-policies --user-name "$user" --query 'AttachedPolicies[].PolicyArn' --output text 2>/dev/null)
    
    # Get inline policies
    local inline_policies
    inline_policies=$(aws iam list-user-policies --user-name "$user" --query 'PolicyNames[]' --output text 2>/dev/null)
    
    if [[ -n "$attached_policies" ]]; then
        echo "Attached Policies:"
        echo "$attached_policies" | tr '\t' '\n' | sed 's/^/  - /'
    fi
    
    if [[ -n "$inline_policies" ]]; then
        echo "Inline Policies:"
        echo "$inline_policies" | tr '\t' '\n' | sed 's/^/  - /'
    fi
}

# Function to create EKS deployment policy
create_eks_policy() {
    local policy_name="$1"
    local cluster_name="$2"
    local region="$3"
    
    info "Creating EKS deployment policy: $policy_name"
    
    # Get cluster ARN
    local cluster_arn
    cluster_arn=$(aws eks describe-cluster --name "$cluster_name" --region "$region" --query 'cluster.arn' --output text)
    
    if [[ -z "$cluster_arn" ]]; then
        error "Could not retrieve cluster ARN for $cluster_name"
        return 1
    fi
    
    # Create policy document
    local policy_doc
    policy_doc=$(cat <<EOF
{
    "Version": "2012-10-17",
    "Statement": [
        {
            "Effect": "Allow",
            "Action": [
                $(printf '"%s",' "${EKS_PERMISSIONS[@]}" | sed 's/,$//')
            ],
            "Resource": [
                "$cluster_arn",
                "${cluster_arn}/nodegroup/*"
            ]
        },
        {
            "Effect": "Allow",
            "Action": [
                $(printf '"%s",' "${ADDITIONAL_PERMISSIONS[@]}" | sed 's/,$//')
            ],
            "Resource": "*"
        },
        {
            "Effect": "Allow",
            "Action": [
                $(printf '"%s",' "${K8S_PERMISSIONS[@]}" | sed 's/,$//')
            ],
            "Resource": "$cluster_arn"
        }
    ]
}
EOF
)
    
    if [[ "$DRY_RUN" == "true" ]]; then
        info "DRY RUN: Would create policy with document:"
        echo "$policy_doc" | jq .
        return 0
    fi
    
    # Check if policy already exists
    local account_id
    account_id=$(aws sts get-caller-identity --query 'Account' --output text)
    local policy_arn="arn:aws:iam::${account_id}:policy/${policy_name}"
    
    if aws iam get-policy --policy-arn "$policy_arn" >/dev/null 2>&1; then
        warn "Policy $policy_name already exists"
        
        # Update policy version
        info "Creating new policy version..."
        aws iam create-policy-version \
            --policy-arn "$policy_arn" \
            --policy-document "$policy_doc" \
            --set-as-default
        
        success "Updated policy $policy_name"
    else
        # Create new policy
        info "Creating new policy..."
        aws iam create-policy \
            --policy-name "$policy_name" \
            --policy-document "$policy_doc" \
            --description "EKS deployment permissions for cluster $cluster_name"
        
        success "Created policy $policy_name"
    fi
    
    echo "$policy_arn"
}

# Function to attach policy to user
attach_policy_to_user() {
    local user="$1"
    local policy_arn="$2"
    
    info "Attaching policy to user '$user'..."
    
    if [[ "$DRY_RUN" == "true" ]]; then
        info "DRY RUN: Would attach policy $policy_arn to user $user"
        return 0
    fi
    
    # Check if policy is already attached
    if aws iam list-attached-user-policies --user-name "$user" --query "AttachedPolicies[?PolicyArn=='$policy_arn']" --output text | grep -q "$policy_arn"; then
        warn "Policy is already attached to user $user"
        return 0
    fi
    
    aws iam attach-user-policy \
        --user-name "$user" \
        --policy-arn "$policy_arn"
    
    success "Attached policy to user $user"
}

# Function to verify permissions
verify_permissions() {
    local user="$1"
    local cluster_name="$2"
    local region="$3"
    
    info "Verifying EKS permissions for user '$user'..."
    
    # Test cluster access
    info "Testing cluster access..."
    if AWS_PROFILE="${user,,}" aws eks describe-cluster --name "$cluster_name" --region "$region" >/dev/null 2>&1; then
        success "✓ User can access EKS cluster"
    else
        error "✗ User cannot access EKS cluster"
        return 1
    fi
    
    # Test cluster versions access
    info "Testing cluster versions access..."
    if AWS_PROFILE="${user,,}" aws eks describe-cluster-versions --region "$region" >/dev/null 2>&1; then
        success "✓ User can access EKS cluster versions"
    else
        error "✗ User cannot access EKS cluster versions"
        return 1
    fi
    
    success "All permission checks passed!"
}

# Interactive mode functions
prompt_for_user() {
    if [[ "$NON_INTERACTIVE" == "true" ]]; then
        if [[ -z "$IAM_USER" ]]; then
            error "IAM user is required in non-interactive mode"
            exit 1
        fi
        return 0
    fi
    
    if [[ -z "$IAM_USER" ]]; then
        echo -n "Enter IAM user name: "
        read -r IAM_USER
    fi
    
    if [[ -z "$IAM_USER" ]]; then
        error "IAM user is required"
        exit 1
    fi
}

prompt_for_cluster() {
    if [[ "$NON_INTERACTIVE" == "true" ]]; then
        if [[ -z "$CLUSTER_NAME" ]]; then
            error "Cluster name is required in non-interactive mode"
            exit 1
        fi
        return 0
    fi
    
    if [[ -z "$CLUSTER_NAME" ]]; then
        # Try to list available clusters
        info "Available EKS clusters:"
        aws eks list-clusters --region "$REGION" --query 'clusters[]' --output table 2>/dev/null || warn "Could not list clusters"
        
        echo -n "Enter EKS cluster name: "
        read -r CLUSTER_NAME
    fi
    
    if [[ -z "$CLUSTER_NAME" ]]; then
        error "Cluster name is required"
        exit 1
    fi
}

# Main function
main() {
    info "Starting IAM EKS Permissions Management"
    
    # Get user and cluster information
    prompt_for_user
    prompt_for_cluster
    
    # Validate prerequisites
    if ! check_iam_user "$IAM_USER"; then
        exit 1
    fi
    
    if ! check_eks_cluster "$CLUSTER_NAME" "$REGION"; then
        exit 1
    fi
    
    # Show current permissions
    info "Current permissions for user '$IAM_USER':"
    get_current_permissions "$IAM_USER"
    
    # Confirm action
    if [[ "$NON_INTERACTIVE" == "false" ]] && [[ "$DRY_RUN" == "false" ]]; then
        if ! confirm "Do you want to grant EKS deployment permissions to user '$IAM_USER' for cluster '$CLUSTER_NAME'?" "y"; then
            info "Operation cancelled"
            exit 0
        fi
    fi
    
    # Create policy
    local policy_name="EKSDeployment-${CLUSTER_NAME}-$(date +%Y%m%d)"
    local policy_arn
    policy_arn=$(create_eks_policy "$policy_name" "$CLUSTER_NAME" "$REGION")
    
    if [[ $? -ne 0 ]]; then
        error "Failed to create policy"
        exit 1
    fi
    
    # Attach policy to user
    attach_policy_to_user "$IAM_USER" "$policy_arn"
    
    # Verify permissions (only if not dry run)
    if [[ "$DRY_RUN" == "false" ]]; then
        info "Waiting for permissions to propagate..."
        sleep 5
        verify_permissions "$IAM_USER" "$CLUSTER_NAME" "$REGION"
    fi
    
    success "EKS permissions management completed!"
    
    if [[ "$DRY_RUN" == "false" ]]; then
        info "You can now deploy to EKS using:"
        info "  oriane-aws-cli --non-interactive deploy-eks --cluster $CLUSTER_NAME --namespace oriane --service-name oriane-search-api-v1 --tag latest"
    fi
}

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --user)
            IAM_USER="$2"
            shift 2
            ;;
        --cluster)
            CLUSTER_NAME="$2"
            shift 2
            ;;
        --region)
            REGION="$2"
            shift 2
            ;;
        --non-interactive)
            NON_INTERACTIVE=true
            shift
            ;;
        --dry-run)
            DRY_RUN=true
            shift
            ;;
        --help|-h)
            usage
            exit 0
            ;;
        *)
            error "Unknown option: $1"
            usage
            exit 1
            ;;
    esac
done

# Set default region from environment if not specified
if [[ -z "$REGION" ]] && [[ -n "$AWS_REGION" ]]; then
    REGION="$AWS_REGION"
fi

# Run main function
main
