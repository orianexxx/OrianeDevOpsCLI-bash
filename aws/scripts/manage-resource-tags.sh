#!/bin/bash

# Resource Tagging Management script
# Manage tags across AWS resources

set -euo pipefail

# Load common utilities and environment
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/utils/common.sh"

# Initialize script
init_script "Resource Tagging Management" "Manage AWS resource tags" true

# Configuration
ACTION=""
RESOURCE_TYPE=""
TAG_KEY=""
TAG_VALUE=""
RESOURCE_ID=""

# Usage
usage() {
    cat << EOF
Usage: $(basename "$0") [OPTIONS]

Manage tags on AWS resources.

ACTIONS:
    --list              List resources and their tags
    --add               Add tags to resources
    --remove            Remove tags from resources
    --update            Update existing tags

OPTIONS:
    --resource-type TYPE    Resource type (ec2, s3, rds, eks, etc.)
    --resource-id ID        Specific resource ID
    --tag-key KEY           Tag key
    --tag-value VALUE       Tag value
    --help                  Show this help message

EXAMPLES:
    $(basename "$0") --list --resource-type ec2
    $(basename "$0") --add --resource-type ec2 --resource-id i-1234567890abcdef0 --tag-key Environment --tag-value prod
    $(basename "$0") --remove --resource-type s3 --resource-id my-bucket --tag-key TempTag

EOF
}

# Parse arguments
parse_arguments() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --list)
                ACTION="list"
                shift
                ;;
            --add)
                ACTION="add"
                shift
                ;;
            --remove)
                ACTION="remove"
                shift
                ;;
            --update)
                ACTION="update"
                shift
                ;;
            --resource-type)
                RESOURCE_TYPE="$2"
                shift 2
                ;;
            --resource-id)
                RESOURCE_ID="$2"
                shift 2
                ;;
            --tag-key)
                TAG_KEY="$2"
                shift 2
                ;;
            --tag-value)
                TAG_VALUE="$2"
                shift 2
                ;;
            --help)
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
}

# List resource tags
list_tags() {
    info "Listing tags for $RESOURCE_TYPE resources..."
    
    case $RESOURCE_TYPE in
        "ec2")
            if [[ -n "$RESOURCE_ID" ]]; then
                aws ec2 describe-tags --filters "Name=resource-id,Values=$RESOURCE_ID" --output table
            else
                aws ec2 describe-instances --query 'Reservations[].Instances[].[InstanceId,Tags]' --output table
            fi
            ;;
        "s3")
            if [[ -n "$RESOURCE_ID" ]]; then
                aws s3api get-bucket-tagging --bucket "$RESOURCE_ID" --output table 2>/dev/null || warn "No tags found for bucket: $RESOURCE_ID"
            else
                local buckets
                buckets=$(aws s3api list-buckets --query 'Buckets[].Name' --output text)
                for bucket in $buckets; do
                    info "Tags for bucket: $bucket"
                    aws s3api get-bucket-tagging --bucket "$bucket" --output table 2>/dev/null || echo "  No tags"
                done
            fi
            ;;
        "rds")
            if [[ -n "$RESOURCE_ID" ]]; then
                aws rds list-tags-for-resource --resource-name "$RESOURCE_ID" --output table
            else
                info "Listing all RDS instance tags..."
                local instances
                instances=$(aws rds describe-db-instances --query 'DBInstances[].DBInstanceArn' --output text)
                for instance_arn in $instances; do
                    info "Tags for RDS instance: $(basename "$instance_arn")"
                    aws rds list-tags-for-resource --resource-name "$instance_arn" --output table
                done
            fi
            ;;
        *)
            error "Resource type '$RESOURCE_TYPE' not supported yet"
            exit 1
            ;;
    esac
}

# Add tags to resources
add_tags() {
    info "Adding tag $TAG_KEY=$TAG_VALUE to $RESOURCE_TYPE resource: $RESOURCE_ID"
    
    case $RESOURCE_TYPE in
        "ec2")
            aws ec2 create-tags --resources "$RESOURCE_ID" --tags "Key=$TAG_KEY,Value=$TAG_VALUE"
            ;;
        "s3")
            # Get existing tags
            local existing_tags
            existing_tags=$(aws s3api get-bucket-tagging --bucket "$RESOURCE_ID" --query 'TagSet' --output json 2>/dev/null || echo '[]')
            
            # Add new tag
            local new_tags
            new_tags=$(echo "$existing_tags" | jq --arg key "$TAG_KEY" --arg value "$TAG_VALUE" '. + [{"Key": $key, "Value": $value}]')
            
            aws s3api put-bucket-tagging --bucket "$RESOURCE_ID" --tagging "TagSet=$new_tags"
            ;;
        "rds")
            aws rds add-tags-to-resource --resource-name "$RESOURCE_ID" --tags "Key=$TAG_KEY,Value=$TAG_VALUE"
            ;;
        *)
            error "Resource type '$RESOURCE_TYPE' not supported yet"
            exit 1
            ;;
    esac
    
    success "Tag added successfully"
}

# Remove tags from resources
remove_tags() {
    info "Removing tag $TAG_KEY from $RESOURCE_TYPE resource: $RESOURCE_ID"
    
    case $RESOURCE_TYPE in
        "ec2")
            aws ec2 delete-tags --resources "$RESOURCE_ID" --tags "Key=$TAG_KEY"
            ;;
        "s3")
            # Get existing tags and filter out the one to remove
            local existing_tags
            existing_tags=$(aws s3api get-bucket-tagging --bucket "$RESOURCE_ID" --query 'TagSet' --output json 2>/dev/null || echo '[]')
            
            local filtered_tags
            filtered_tags=$(echo "$existing_tags" | jq --arg key "$TAG_KEY" 'map(select(.Key != $key))')
            
            if [[ "$filtered_tags" == "[]" ]]; then
                aws s3api delete-bucket-tagging --bucket "$RESOURCE_ID"
            else
                aws s3api put-bucket-tagging --bucket "$RESOURCE_ID" --tagging "TagSet=$filtered_tags"
            fi
            ;;
        "rds")
            aws rds remove-tags-from-resource --resource-name "$RESOURCE_ID" --tag-keys "$TAG_KEY"
            ;;
        *)
            error "Resource type '$RESOURCE_TYPE' not supported yet"
            exit 1
            ;;
    esac
    
    success "Tag removed successfully"
}

# Update tags (remove old, add new)
update_tags() {
    info "Updating tag $TAG_KEY to $TAG_VALUE on $RESOURCE_TYPE resource: $RESOURCE_ID"
    
    # This is essentially remove + add
    remove_tags 2>/dev/null || true  # Don't fail if tag doesn't exist
    add_tags
    
    success "Tag updated successfully"
}

# Validate input
validate_input() {
    if [[ -z "$ACTION" ]]; then
        error "Action must be specified"
        usage
        exit 1
    fi
    
    if [[ -z "$RESOURCE_TYPE" ]]; then
        error "Resource type must be specified"
        usage
        exit 1
    fi
    
    if [[ "$ACTION" != "list" ]]; then
        if [[ -z "$RESOURCE_ID" ]]; then
            error "Resource ID must be specified for action: $ACTION"
            usage
            exit 1
        fi
        
        if [[ -z "$TAG_KEY" ]]; then
            error "Tag key must be specified for action: $ACTION"
            usage
            exit 1
        fi
        
        if [[ "$ACTION" == "add" ]] || [[ "$ACTION" == "update" ]]; then
            if [[ -z "$TAG_VALUE" ]]; then
                error "Tag value must be specified for action: $ACTION"
                usage
                exit 1
            fi
        fi
    fi
}

# Main function
main() {
    parse_arguments "$@"
    validate_input
    require_aws
    
    info "Starting resource tagging operation..."
    
    case $ACTION in
        "list")
            list_tags
            ;;
        "add")
            add_tags
            ;;
        "remove")
            remove_tags
            ;;
        "update")
            update_tags
            ;;
        *)
            error "Unknown action: $ACTION"
            exit 1
            ;;
    esac
    
    success "Tagging operation completed!"
}

# Run main function
main "$@"
